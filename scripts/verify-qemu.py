#!/usr/bin/env python3
"""Smoke-test a Yuno live ISO on Linux with QEMU, Pillow and optional OVMF."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

from PIL import Image


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iso", required=True, type=Path)
    parser.add_argument("--out-dir", required=True, type=Path)
    parser.add_argument("--mode", choices=("bios", "uefi", "both"), default="both")
    parser.add_argument("--ovmf-code", type=Path,
                        default=Path("/usr/share/OVMF/OVMF_CODE_4M.fd"))
    parser.add_argument("--ovmf-vars", type=Path,
                        default=Path("/usr/share/OVMF/OVMF_VARS_4M.fd"))
    parser.add_argument("--timeout", type=int, default=150, help="seconds per mode")
    args = parser.parse_args()
    if args.timeout <= 2:
        parser.error("--timeout must allow a sample after the 2-second bootloader capture")
    return args


def qemu_command(args, mode, kvm, output, work):
    cpu = ["-enable-kvm", "-cpu", "host"] if kvm else ["-cpu", "max"]
    command = [
        "qemu-system-x86_64", *cpu,
        "-m", "4096", "-smp", "4", "-vga", "vmware",
        "-netdev", "user,id=n0", "-device", "e1000,netdev=n0",
        "-cdrom", str(args.iso.resolve()), "-boot", "d",
        "-display", "none", "-serial", f"file:{output / 'serial.log'}",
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


def connect(sock, path, process, deadline):
    sock.settimeout(5)
    while time.monotonic() < deadline:
        try:
            sock.connect(str(path))
            return
        except (FileNotFoundError, ConnectionRefusedError):
            wait_until(process, time.monotonic() + 0.05)
    raise TimeoutError("QMP socket did not become ready")


def receive(stream):
    line = stream.readline()
    if not line:
        raise RuntimeError("QEMU closed QMP unexpectedly (see qemu.log)")
    return json.loads(line)


def execute(stream, command, **arguments):
    request = {"execute": command, "arguments": arguments}
    stream.write(json.dumps(request).encode() + b"\r\n")
    stream.flush()
    # Only one request is outstanding, but asynchronous events can interleave.
    while True:
        reply = receive(stream)
        if "error" in reply:
            raise RuntimeError(f"{command}: {reply['error']}")
        if "return" in reply:
            return reply["return"]


def capture(stream, ppm):
    execute(stream, "screendump", filename=str(ppm))
    with Image.open(ppm) as source:
        frame = source.convert("RGB")
    digest = hashlib.sha256(frame.tobytes()).hexdigest()
    # The V channel is zero exactly when all three RGB channels are zero.
    black = frame.convert("HSV").getchannel("V").histogram()[0]
    pixels = frame.width * frame.height
    return frame, digest, 100 * (pixels - black) / pixels


def sample_boot(stream, process, start, timeout, output, work, result):
    if "QMP" not in receive(stream):
        raise RuntimeError("Missing QMP greeting")
    execute(stream, "qmp_capabilities")

    rapid = {12, 13, 14, 24, 25, 26}
    schedule = sorted({2, *rapid, *range(6, timeout, 6), timeout})
    schedule = [second for second in schedule if second <= timeout]
    milestones = {2: ["01-bootloader"], timeout: ["04-final"]}
    if timeout >= 12:
        milestones.setdefault(12, []).append("02-plymouth")
    if timeout >= 25:
        milestones.setdefault(25, []).append("02b-plymouth-late")
    if timeout > 12:
        middle = min(schedule[1:-1], key=lambda t: abs(t - timeout / 2))
        milestones.setdefault(middle, []).append("03-midboot")

    hashes = set()
    plymouth = set()
    rendered = False
    for second in schedule:
        wait_until(process, start + second)
        elapsed = time.monotonic() - start
        frame, digest, percent = capture(stream, work / "screen.ppm")
        if second == 2:
            execute(stream, "send-key", keys=[{"type": "qcode", "data": "ret"}])
        elif percent > 0:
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

    if process.poll() is not None:
        raise RuntimeError(f"QEMU exited early with status {process.returncode}")
    if not rendered:
        raise RuntimeError("All post-bootloader samples were black")


def verify(args, mode, kvm):
    output = args.out_dir.resolve() / mode
    result = {
        "passed": False, "kvm_enabled": kvm, "screenshots": {}, "samples": [],
        "unique_frame_count": 0, "plymouth_frames_changed": False,
        "final_non_black_pct": None,
    }
    try:
        output.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="yuno-", dir="/tmp") as directory:
            work = Path(directory)
            command = qemu_command(args, mode, kvm, output, work)
            with (output / "qemu.log").open("wb") as log:
                start = time.monotonic()
                process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
                try:
                    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                        connect(sock, work / "qmp.sock", process, start + min(10, args.timeout))
                        with sock.makefile("rwb") as stream:
                            sample_boot(stream, process, start, args.timeout, output, work, result)
                finally:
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
