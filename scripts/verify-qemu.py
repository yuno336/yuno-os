#!/usr/bin/env python3
"""Smoke-test a Yuno live ISO on Linux with QEMU (virtio-gpu DRM), QMP screenshots,
serial console live-OS inspection, and optional OVMF UEFI firmware.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import threading
import time

from PIL import Image

QCODE_MAP = {
    " ": "spc",
    ",": "comma",
    ".": "dot",
    "-": "minus",
    "=": "equal",
    "/": "slash",
}

SHIFT_QCODE_MAP = {
    "_": "minus",
}


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iso", required=True, type=Path)
    parser.add_argument("--out-dir", required=True, type=Path)
    parser.add_argument("--mode", choices=("bios", "uefi", "both"), default="both")
    parser.add_argument("--ovmf-code", type=Path,
                        default=Path("/usr/share/OVMF/OVMF_CODE_4M.fd"))
    parser.add_argument("--ovmf-vars", type=Path,
                        default=Path("/usr/share/OVMF/OVMF_VARS_4M.fd"))
    parser.add_argument("--timeout", type=int, default=260, help="seconds per mode")
    args = parser.parse_args()
    if args.timeout <= 20:
        parser.error("--timeout must be > 20 seconds")
    return args


def qemu_command(args, mode, kvm, work):
    cpu = ["-enable-kvm", "-cpu", "host"] if kvm else ["-cpu", "max"]
    command = [
        "qemu-system-x86_64", *cpu,
        "-m", "4096", "-smp", "4",
        "-vga", "virtio",
        "-netdev", "user,id=n0", "-device", "e1000,netdev=n0",
        "-cdrom", str(args.iso.resolve()), "-boot", "d",
        "-display", "none",
        "-serial", f"unix:{work / 'serial.sock'},server=on,wait=off",
        "-qmp", f"unix:{work / 'qmp.sock'},server=on,wait=off",
    ]
    if mode == "uefi":
        variables = work / "OVMF_VARS.fd"
        shutil.copyfile(args.ovmf_vars, variables)
        variables.chmod(0o600)
        code = str(args.ovmf_code.resolve()).replace(",", ",,")
        command.extend([
            "-drive", f"if=pflash,format=raw,unit=0,readonly=on,file={code}",
            "-drive", f"if=pflash,format=raw,unit=1,file={variables}",
        ])
    return command


def wait_until(process, deadline):
    try:
        status = process.wait(timeout=max(0, deadline - time.monotonic()))
    except subprocess.TimeoutExpired:
        return
    raise RuntimeError(f"QEMU exited early with status {status} (see qemu.log)")


def connect_unix(path, process, deadline):
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(5)
    while time.monotonic() < deadline:
        try:
            sock.connect(str(path))
            return sock
        except (FileNotFoundError, ConnectionRefusedError):
            wait_until(process, time.monotonic() + 0.05)
    sock.close()
    raise TimeoutError(f"Socket did not become ready: {path}")


class SerialMonitor:
    """Continuously logs serial console output and runs live diagnostics after login prompt."""

    def __init__(self, sock, log_path):
        self.sock = sock
        self.log_path = log_path
        self.lock = threading.Lock()
        self.buffer = bytearray()
        self.stop_event = threading.Event()
        self.probed = False
        self.probe_done = False
        self.thread = threading.Thread(target=self._run, daemon=True)
        self.thread.start()

    def _run(self):
        self.sock.settimeout(0.5)
        with self.log_path.open("wb") as fp:
            while not self.stop_event.is_set():
                try:
                    data = self.sock.recv(4096)
                    if not data:
                        break
                    fp.write(data)
                    fp.flush()
                    with self.lock:
                        self.buffer.extend(data)
                except socket.timeout:
                    continue
                except OSError:
                    break

    def text(self):
        with self.lock:
            return self.buffer.decode("utf-8", errors="replace")

    def check_probe_done(self):
        txt = self.text()
        for line in txt.splitlines():
            if line.strip() == "===YUNO_LIVE_PROBE_DONE===":
                self.probe_done = True
                break
        return self.probe_done

    def start_probe(self):
        if self.probed:
            return
        if "login:" in self.text():
            self.probed = True
            threading.Thread(target=self._drive_login_probe, daemon=True).start()

    def _drive_login_probe(self):
        try:
            time.sleep(0.5)
            self.sock.sendall(b"user\n")
            deadline = time.monotonic() + 12.0
            while time.monotonic() < deadline:
                tail = self.text()[-240:]
                if "Password:" in tail:
                    self.sock.sendall(b"live\n")
                    break
                time.sleep(0.3)
            deadline = time.monotonic() + 12.0
            while time.monotonic() < deadline:
                tail = self.text()[-240:]
                if "$ " in tail or "# " in tail or "user@" in tail:
                    break
                time.sleep(0.3)
            cmd = (
                "printf '===YUNO_LIVE_PROBE_%s===\\n' START; "
                "uname -a; "
                "id user || true; "
                "cat /proc/cmdline; "
                "systemctl is-active sddm earlyoom NetworkManager || true; "
                "/usr/sbin/swapon --show || true; "
                "/usr/sbin/sysctl vm.max_map_count kernel.split_lock_mitigate net.ipv4.tcp_congestion_control || true; "
                "ls -la /dev/ntsync /dev/dri || true; "
                "loginctl list-sessions --no-legend || true; "
                "ps -ef | grep -E 'sddm|kwin|plasmashell|plymouth|Xorg' | grep -v grep || true; "
                "pgrep -x kwin_wayland >/dev/null && printf 'PROBE_KWIN=%s\\n' ok || true; "
                "pgrep -x plasmashell >/dev/null && printf 'PROBE_PLASMA=%s\\n' ok || true; "
                "yuno-settings --knows system/display && yuno-settings --knows kcm_kscreen && printf 'PROBE_YUNO_SETTINGS=%s\\n' ok || true; "
                "XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 dolphin --version && ls /usr/lib/*/libyuno-files-private.so.* >/dev/null 2>&1 && ls /usr/lib/*/libyuno-archive.so.* >/dev/null 2>&1 && printf 'PROBE_YUNO_FILES=%s\\n' ok || true; "
                "command -v yuno-taskmanager >/dev/null && command -v yuno-diskmanager >/dev/null && grep -q '^Look=windows10' /etc/xdg/yunoshellrc && printf 'PROBE_WIN10_UI=%s\\n' ok || true; "
                "grep -E '^plugin=' ~/.config/plasma-org.kde.plasma.desktop-appletsrc 2>/dev/null | sort -u || true; "
                "XDG_RUNTIME_DIR=/run/user/1000 journalctl --user -b _COMM=plasmashell --no-pager -n 25 || true; "
                "sudo -n journalctl -b -u live-config -u sddm --no-pager -n 30 || true; "
                "printf '===YUNO_LIVE_PROBE_%s===\\n' DONE\n"
            )
            self.sock.sendall(cmd.encode("utf-8"))
        except OSError:
            pass

    def close(self):
        self.stop_event.set()
        try:
            self.sock.close()
        except OSError:
            pass
        self.thread.join(timeout=2)


def receive(stream):
    line = stream.readline()
    if not line:
        raise RuntimeError("QEMU closed QMP unexpectedly (see qemu.log)")
    return json.loads(line)


def execute(stream, command, **arguments):
    request = {"execute": command, "arguments": arguments}
    stream.write(json.dumps(request).encode() + b"\r\n")
    stream.flush()
    while True:
        reply = receive(stream)
        if "error" in reply:
            raise RuntimeError(f"{command}: {reply['error']}")
        if "return" in reply:
            return reply["return"]


def send_qkey(stream, *qcodes):
    keys = [{"type": "qcode", "data": k} for k in qcodes]
    execute(stream, "send-key", keys=keys)


def type_text(stream, text):
    for ch in text:
        if "a" <= ch <= "z" or "0" <= ch <= "9":
            send_qkey(stream, ch)
        elif "A" <= ch <= "Z":
            send_qkey(stream, "shift", ch.lower())
        elif ch in QCODE_MAP:
            send_qkey(stream, QCODE_MAP[ch])
        elif ch in SHIFT_QCODE_MAP:
            send_qkey(stream, "shift", SHIFT_QCODE_MAP[ch])
        else:
            raise ValueError(f"Unsupported key character: {ch!r}")
        time.sleep(0.02)


def capture(stream, ppm):
    execute(stream, "screendump", filename=str(ppm))
    with Image.open(ppm) as source:
        frame = source.convert("RGB")
    digest = hashlib.sha256(frame.tobytes()).hexdigest()
    black = frame.convert("HSV").getchannel("V").histogram()[0]
    pixels = frame.width * frame.height
    return frame, digest, 100 * (pixels - black) / pixels


def wait_for_grub_uefi(stream, process, start, output, work, result):
    """Wait until GRUB menu (>4% non-black pixels) replaces TianoCore splash (~1.8%)."""
    frame = None
    for sec in range(2, 25, 2):
        wait_until(process, start + sec)
        frame, digest, pct = capture(stream, work / "screen.ppm")
        if pct > 4.0:
            frame.save(output / "01-bootloader.png")
            result["screenshots"]["01-bootloader"] = str(output / "01-bootloader.png")
            result["samples"].append({"seconds": round(time.monotonic() - start, 3), "sha256": digest, "non_black_pct": pct})
            send_qkey(stream, "ret")
            return sec
    if frame is not None:
        frame.save(output / "01-bootloader.png")
        result["screenshots"]["01-bootloader"] = str(output / "01-bootloader.png")
    send_qkey(stream, "ret")
    return 24


def sample_boot(stream, serial_mon, process, mode, start, timeout, output, work, result):
    if "QMP" not in receive(stream):
        raise RuntimeError("Missing QMP greeting")
    execute(stream, "qmp_capabilities")

    if mode == "bios":
        wait_until(process, start + 2)
        frame, digest, pct = capture(stream, work / "screen.ppm")
        frame.save(output / "01-bootloader.png")
        result["screenshots"]["01-bootloader"] = str(output / "01-bootloader.png")
        result["samples"].append({"seconds": round(time.monotonic() - start, 3), "sha256": digest, "non_black_pct": pct})
        # Append serial console + journald console forwarding while keeping 'quiet splash'
        send_qkey(stream, "tab")
        time.sleep(0.4)
        type_text(stream, " console=ttyS0,115200 console=tty0 systemd.journald.forward_to_console=1")
        time.sleep(0.3)
        send_qkey(stream, "ret")
        boot_start = 4
    else:
        boot_start = wait_for_grub_uefi(stream, process, start, output, work, result)

    rapid = set(range(boot_start + 8, min(timeout, boot_start + 35), 2))
    schedule = sorted({*rapid, *range(boot_start + 8, timeout, 8), timeout})
    schedule = [s for s in schedule if boot_start < s <= timeout]

    milestones = {timeout: ["04-final"]}
    if len(schedule) > 2:
        mid = schedule[len(schedule) // 2]
        milestones.setdefault(mid, []).append("03-midboot")

    hashes = set()
    plymouth = set()
    rendered = False
    ply_early_saved = False
    ply_mid_target = None
    ply_late_target = None
    for second in schedule:
        wait_until(process, start + second)
        elapsed = time.monotonic() - start
        frame, digest, percent = capture(stream, work / "screen.ppm")
        if percent >= 0.3:
            rendered = True
        hashes.add(digest)
        if second in rapid:
            plymouth.add(digest)
        result["samples"].append({
            "seconds": round(elapsed, 3), "sha256": digest, "non_black_pct": percent,
        })
        result["unique_frame_count"] = len(hashes)
        result["plymouth_frames_changed"] = len(plymouth) > 1
        if second == timeout:
            result["final_non_black_pct"] = percent
        for name in milestones.get(second, []):
            path = output / f"{name}.png"
            frame.save(path)
            result["screenshots"][name] = str(path)
        if not ply_early_saved and percent >= 95.0 and second <= boot_start + 36:
            path = output / "02a-plymouth-early.png"
            frame.save(path)
            result["screenshots"]["02a-plymouth-early"] = str(path)
            ply_early_saved = True
            ply_mid_target = second + 4
            ply_late_target = second + 12
        elif ply_mid_target is not None and second >= ply_mid_target:
            path = output / "02-plymouth.png"
            frame.save(path)
            result["screenshots"]["02-plymouth"] = str(path)
            ply_mid_target = None
        elif ply_late_target is not None and second >= ply_late_target:
            path = output / "02b-plymouth-late.png"
            frame.save(path)
            result["screenshots"]["02b-plymouth-late"] = str(path)
            ply_late_target = None
        if not ply_early_saved and second >= boot_start + 20 and "02a-plymouth-early" not in result["screenshots"]:
            path = output / "02a-plymouth-early.png"
            frame.save(path)
            result["screenshots"]["02a-plymouth-early"] = str(path)
        if not ply_early_saved and second >= boot_start + 22 and "02-plymouth" not in result["screenshots"]:
            path = output / "02-plymouth.png"
            frame.save(path)
            result["screenshots"]["02-plymouth"] = str(path)

    # Trigger and wait for serial OS probe after final desktop frame is captured (BIOS has ttyS0)
    if mode == "bios":
        probe_wait_end = time.monotonic() + 25.0
        while not serial_mon.check_probe_done() and time.monotonic() < probe_wait_end:
            serial_mon.start_probe()
            time.sleep(0.5)
        serial_mon.check_probe_done()

    if process.poll() is not None:
        raise RuntimeError(f"QEMU exited early with status {process.returncode}")

    serial_text = serial_mon.text()
    result["serial_bytes"] = len(serial_text)
    result["live_probe_completed"] = serial_mon.probe_done
    result["live_user_exists"] = "uid=1000(user)" in serial_text
    result["kwin_running"] = "PROBE_KWIN=ok" in serial_text
    result["plasma_running"] = "PROBE_PLASMA=ok" in serial_text
    result["yuno_shell_active"] = "plugin=org.yuno.start" in serial_text and "plugin=org.yuno.taskbar" in serial_text
    result["yuno_apps_ready"] = (
        "PROBE_YUNO_SETTINGS=ok" in serial_text
        and "PROBE_YUNO_FILES=ok" in serial_text
        and "PROBE_WIN10_UI=ok" in serial_text
    )
    result["yuno_qml_clean"] = (
        "DBus.Properties is not a type" not in serial_text
        and "Kicker.SimpleFavoritesModel is not a type" not in serial_text
        and 'error when loading applet "org.yuno.' not in serial_text
    )
    if "Kernel panic" in serial_text:
        raise RuntimeError("Kernel panic detected in serial.log")
    if not rendered:
        raise RuntimeError("All post-bootloader samples stayed black (<0.3% non-black)")
    if (result.get("final_non_black_pct") or 0.0) < 0.3:
        raise RuntimeError(f"Final desktop/greeter screen stayed black ({result.get('final_non_black_pct'):.4f}% non-black)")
    if mode == "bios":
        if not serial_mon.probe_done:
            raise RuntimeError("Serial live-OS probe did not complete (user login or ttyS0 stalled)")
        if not result["live_user_exists"]:
            raise RuntimeError("Live user 'user' (uid=1000) missing in serial probe")
        if not result["kwin_running"]:
            raise RuntimeError("kwin_wayland not running in final serial probe")
        if not result["yuno_shell_active"]:
            raise RuntimeError("org.yuno.start / org.yuno.taskbar not active in plasma-org.kde.plasma.desktop-appletsrc")
        if not result["yuno_apps_ready"]:
            raise RuntimeError("yuno-settings or yuno-files missing in live OS")
        if not result["yuno_qml_clean"]:
            raise RuntimeError("QML component load failure detected in plasmashell journal")


def verify(args, mode, kvm):
    output = args.out_dir.resolve() / mode
    result = {
        "passed": False, "kvm_enabled": kvm, "screenshots": {}, "samples": [],
        "unique_frame_count": 0, "plymouth_frames_changed": False,
        "final_non_black_pct": None, "serial_bytes": 0, "live_probe_completed": False,
    }
    try:
        output.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="yuno-", dir="/tmp") as directory:
            work = Path(directory)
            command = qemu_command(args, mode, kvm, work)
            with (output / "qemu.log").open("wb") as log:
                start = time.monotonic()
                process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
                serial_mon = None
                try:
                    qmp_sock = connect_unix(work / "qmp.sock", process, start + min(15, args.timeout))
                    serial_sock = connect_unix(work / "serial.sock", process, start + min(15, args.timeout))
                    serial_mon = SerialMonitor(serial_sock, output / "serial.log")
                    with qmp_sock, qmp_sock.makefile("rwb") as stream:
                        sample_boot(stream, serial_mon, process, mode, start, args.timeout, output, work, result)
                finally:
                    if serial_mon is not None:
                        serial_mon.close()
                    if process.poll() is None:
                        process.terminate()
                        try:
                            process.wait(timeout=5)
                        except subprocess.TimeoutExpired:
                            process.kill()
                            process.wait()
        result["passed"] = True
    except (OSError, RuntimeError, ValueError) as error:
        result["error"] = str(error)
    return result


def main():
    args = parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    modes = ("bios", "uefi") if args.mode == "both" else (args.mode,)
    results = {mode: verify(args, mode, kvm) for mode in modes}
    report = {"iso": str(args.iso.resolve()), "kvm_enabled": kvm, "modes": results}
    path = args.out_dir / "qemu-report.json"
    path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    for mode, result in results.items():
        print(f"{mode}: {result.get('error', 'passed')}")
    return int(any(not result["passed"] for result in results.values()))


if __name__ == "__main__":
    raise SystemExit(main())
