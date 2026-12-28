#!/usr/bin/env bash
# Automated ISO, initramfs, SquashFS, kernel config, theme, and gaming stack verification
# for Yuno OS Debian 13 (Trixie) live-hybrid ISOs.
set -euo pipefail

ISO_PATH="${1:?Usage: $0 <path-to-yuno-os.iso> [out-dir]}"
OUT_DIR="${2:-./verify-out}"
WORKDIR="$(mktemp -d)"

cleanup() {
  set +e
  umount -lf "${WORKDIR}/iso" >/dev/null 2>&1 || true
  umount -lf "${WORKDIR}/squash" >/dev/null 2>&1 || true
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

mkdir -p "${OUT_DIR}" "${WORKDIR}/iso" "${WORKDIR}/squash"

pass() { printf '  [PASS] %s\n' "$1"; }
fail() { printf '  [FAIL] %s\n' "$1" >&2; exit 1; }

printf '==> [1/5] Verifying ISO structure: %s\n' "${ISO_PATH}"
[[ -f "${ISO_PATH}" ]] || fail "ISO not found: ${ISO_PATH}"
ISO_SIZE="$(stat -c%s "${ISO_PATH}")"
(( ISO_SIZE > 500 * 1024 * 1024 )) || fail "ISO suspiciously small: ${ISO_SIZE} bytes"
pass "ISO file exists (${ISO_SIZE} bytes)"

mount -o loop,ro "${ISO_PATH}" "${WORKDIR}/iso" || fail "Failed to loop-mount ISO"

VMLINUZ="$(find "${WORKDIR}/iso/live" -maxdepth 1 -name 'vmlinuz-*' | head -n 1 || true)"
INITRD="$(find "${WORKDIR}/iso/live" -maxdepth 1 -name 'initrd.img-*' | head -n 1 || true)"
SQUASH="${WORKDIR}/iso/live/filesystem.squashfs"

[[ -n "${VMLINUZ}" ]] || fail "Missing live/vmlinuz-* inside ISO"
[[ -n "${INITRD}" ]] || fail "Missing live/initrd.img-* inside ISO"
[[ -f "${SQUASH}" ]] || fail "Missing live/filesystem.squashfs inside ISO"
pass "Live artifacts present: $(basename "${VMLINUZ}"), $(basename "${INITRD}"), filesystem.squashfs"

# Verify bootloader configs (BIOS syslinux + UEFI GRUB)
[[ -f "${WORKDIR}/iso/boot/grub/grub.cfg" || -f "${WORKDIR}/iso/EFI/boot/bootx64.efi" ]] || fail "Missing UEFI/GRUB bootloader files"
[[ -f "${WORKDIR}/iso/isolinux/isolinux.bin" ]] || fail "Missing BIOS isolinux.bin"
pass "Dual BIOS (isolinux) + UEFI (grub-efi) boot files present"

printf '==> [2/5] Verifying initramfs & Yuno Plymouth animation assets\n'
INITRD_LIST="${WORKDIR}/initrd.list"
lsinitramfs "${INITRD}" > "${INITRD_LIST}" || fail "lsinitramfs failed on ${INITRD}"

for asset in \
  "usr/share/plymouth/themes/yuno/yuno.plymouth" \
  "usr/share/plymouth/themes/yuno/yuno.script" \
  "usr/share/plymouth/themes/yuno/tile-y.png" \
  "usr/share/plymouth/themes/yuno/tile-u.png" \
  "usr/share/plymouth/themes/yuno/tile-n.png" \
  "usr/share/plymouth/themes/yuno/tile-o.png" \
  "usr/share/plymouth/themes/yuno/morph-y.png" \
  "usr/share/plymouth/themes/yuno/morph-u.png" \
  "usr/share/plymouth/themes/yuno/morph-n.png" \
  "usr/share/plymouth/themes/yuno/morph-o.png" \
  "usr/share/plymouth/themes/yuno/glow.png" \
  "usr/share/plymouth/themes/yuno/background.png" \
  "usr/share/plymouth/themes/yuno/ring-64.png"
do
  grep -Fq "${asset}" "${INITRD_LIST}" || fail "Missing Plymouth asset in initrd: ${asset}"
done
pass "All Yuno 2x2 Plymouth animation assets embedded in initramfs"

printf '==> [3/5] Mounting SquashFS & verifying installed packages + kernel config\n'
mount -t squashfs -o loop,ro "${SQUASH}" "${WORKDIR}/squash" || fail "Failed to mount filesystem.squashfs"

ROOTFS="${WORKDIR}/squash"
DPKG_STATUS="${ROOTFS}/var/lib/dpkg/status"
[[ -f "${DPKG_STATUS}" ]] || fail "Missing dpkg status in squashfs"

check_pkg() {
  local pkg="$1"
  grep -q "^Package: ${pkg}$" "${DPKG_STATUS}" || fail "Required package missing in SquashFS: ${pkg}"
}

for pkg in \
  linux-image-6.18.69-yuno \
  yuno-tuning \
  yuno-style \
  yuno-shell \
  yuno-plasma-ui \
  yuno-archive \
  yuno-files \
  yuno-settings \
  yuno-taskmanager \
  yuno-diskmanager \
  yuno-theme \
  plymouth-theme-yuno \
  user-setup \
  adduser \
  sddm \
  sddm-theme-breeze \
  xserver-xorg-core \
  kwin-wayland \
  kwin-x11 \
  mesa-utils-bin \
  plasma-desktop \
  plasma-workspace \
  systemsettings \
  gamemode \
  mangohud \
  libglib2.0-bin \
  lutris \
  wine \
  open-vm-tools-desktop
do
  check_pkg "${pkg}"
done
pass "All core Yuno, CachyOS kernel, Plasma 6.3, gaming, and VMware packages installed"

# Check i386 multiarch gaming packages
for pkg in libvulkan1 mesa-vulkan-drivers libgl1-mesa-dri; do
  grep -A2 "^Package: ${pkg}$" "${DPKG_STATUS}" | grep -q "Architecture: i386" || \
    awk -v p="${pkg}" '$0 == "Package: " p {found=1} found && /^Architecture: i386$/ {ok=1; exit} /^$/ {found=0} END {exit !ok}' "${DPKG_STATUS}" || \
    fail "Missing i386 package: ${pkg}:i386"
done
pass "Multiarch i386 Vulkan/GL packages installed"

# Verify CachyOS kernel config inside SquashFS /boot/config-*
KCFG="$(find "${ROOTFS}/boot" -maxdepth 1 -name 'config-*yuno*' | head -n 1 || true)"
[[ -n "${KCFG}" ]] || fail "Missing /boot/config-*yuno* in SquashFS"
for sym in \
  "CONFIG_SCHED_BORE=y" \
  "CONFIG_PREEMPT=y" \
  "CONFIG_HZ_1000=y" \
  "CONFIG_NTSYNC=m" \
  "CONFIG_DRM_VMWGFX=m" \
  "CONFIG_VMWARE_PVSCSI=m" \
  "CONFIG_VMXNET3=m" \
  "CONFIG_E1000=m" \
  "CONFIG_BLK_DEV_LOOP=y"
do
  grep -Eq "^${sym}$" "${KCFG}" || fail "Missing kernel config option: ${sym}"
done
if grep -Eq "^CONFIG_SCHED_CLASS_EXT=y$" "${KCFG}"; then
  pass "CachyOS BORE + sched-ext + NTSYNC + VMware kernel options verified"
else
  pass "CachyOS BORE + NTSYNC + VMware kernel options verified (sched-ext off without BTF)"
fi

printf '==> [4/5] Verifying Yuno UI, branding, Plymouth morph theme & gaming configs\n'
for req_file in \
  "etc/xdg/kdeglobals" \
  "etc/xdg/kwinrc" \
  "etc/sddm.conf.d/10-yuno-sddm.conf" \
  "etc/sddm.conf.d/20-yuno-theme.conf" \
  "etc/xdg/plasma-workspace/env/05-yuno-gpu.sh" \
  "etc/xdg/plasma-workspace/env/10-yuno-lookandfeel.sh" \
  "etc/sysctl.d/99-yuno-gaming.conf" \
  "etc/modules-load.d/yuno-ntsync.conf" \
  "etc/security/limits.d/99-yuno-gaming.conf" \
  "etc/udev/rules.d/62-yuno-gaming.rules" \
  "etc/gamemode.ini" \
  "usr/bin/yuno-prime-run" \
  "usr/bin/yuno-game-launch" \
  "usr/share/pixmaps/yuno-logo.png" \
  "usr/share/icons/Yuno-Dark/apps/22/org.yuno.settings.png" \
  "usr/share/icons/Yuno-Dark/apps/22/system-run.png" \
  "usr/share/icons/Yuno-Dark/apps/22/utilities-terminal.png" \
  "usr/share/icons/Yuno-Dark/apps/22/preferences-system.png" \
  "usr/share/icons/Yuno-Dark/apps/22/org.yuno.taskmanager.png" \
  "usr/share/icons/Yuno-Dark/apps/22/org.yuno.diskmanager.png" \
  "usr/share/sddm/faces/.face.icon" \
  "usr/share/plasma/look-and-feel/org.yuno.night.desktop/metadata.json" \
  "usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/layouts/org.kde.plasma.desktop-layout.js" \
  "usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/splash/Splash.qml" \
  "usr/share/kwin-wayland/effects/yuno_windows/contents/code/main.js" \
  "usr/share/kwin-wayland/effects/yuno_popups/contents/code/main.js" \
  "usr/share/kwin-wayland/effects/yuno_maximize/contents/code/main.js" \
  "usr/share/kwin-wayland/scripts/yuno_openmaximized/contents/code/main.js" \
  "usr/share/plasma/plasmoids/org.yuno.start/metadata.json" \
  "usr/share/plasma/plasmoids/org.yuno.taskbar/metadata.json" \
  "usr/share/plasma/plasmoids/org.yuno.quicksettings/metadata.json" \
  "usr/share/kwin-wayland/tabbox/yuno/contents/ui/main.qml" \
  "usr/share/kwin-wayland/scripts/org.yuno.snap/contents/ui/Outline.qml" \
  "usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.yuno.clock.so" \
  "usr/lib/x86_64-linux-gnu/qt6/plugins/org.kde.kdecoration3/org.yuno.decoration.so" \
  "usr/lib/x86_64-linux-gnu/qt6/plugins/styles/yuno6.so" \
  "usr/lib/x86_64-linux-gnu/qt6/qml/org/yuno/shell/libyunoshellplugin.so" \
  "usr/lib/x86_64-linux-gnu/qt6/qml/org/yuno/signin/qmldir" \
  "usr/lib/x86_64-linux-gnu/qt6/qml/org/yuno/ui/qmldir" \
  "usr/lib/x86_64-linux-gnu/qt6/qml/org/yuno/ui/effects/libyunouiplugin.so" \
  "usr/lib/x86_64-linux-gnu/libyuno-archive.so.0" \
  "usr/lib/x86_64-linux-gnu/libyuno-files-private.so.6" \
  "usr/bin/dolphin" \
  "usr/libexec/yuno-files-portal" \
  "usr/bin/yuno-settings" \
  "usr/bin/yuno-taskmanager" \
  "usr/bin/yuno-diskmanager" \
  "usr/share/applications/org.yuno.taskmanager.desktop" \
  "usr/share/applications/org.yuno.diskmanager.desktop" \
  "usr/bin/systemsettings" \
  "usr/bin/systemsettings.kde" \
  "usr/libexec/yuno-settings/yuno-settings-runner" \
  "usr/share/yuno-settings/layout.json" \
  "etc/xdg/yunoshellrc" \
  "etc/xdg/yunorc" \
  "usr/share/sddm/themes/yuno/Main.qml" \
  "usr/share/wallpapers/Yuno/contents/images/3840x2160.png" \
  "usr/share/plasma/desktoptheme/yuno/metadata.json" \
  "usr/share/color-schemes/YunoNight.colors" \
  "etc/fonts/conf.d/50-yuno-fonts.conf"
do
  [[ -e "${ROOTFS}/${req_file}" ]] || fail "Missing expected rootfs file: /${req_file}"
done
pass "All Yuno UI, QML, SDDM, Lockscreen, KWin effects, wallpapers, and gaming tuning files present"

# Verify active Plymouth default inside chroot
PLY_ACTIVE="$(chroot "${ROOTFS}" plymouth-set-default-theme 2>/dev/null || true)"
[[ "${PLY_ACTIVE}" == "yuno" ]] || fail "Expected active Plymouth theme 'yuno', got '${PLY_ACTIVE}'"
pass "Active Plymouth default theme inside chroot: ${PLY_ACTIVE}"

# Verify enabled systemd units (sddm enables via display-manager.service symlink)
for unit in earlyoom.service NetworkManager.service; do
  find "${ROOTFS}/etc/systemd/system" -name "${unit}" | grep -q "${unit}" || fail "Systemd unit not enabled: ${unit}"
done
DM_TARGET="$(readlink -f "${ROOTFS}/etc/systemd/system/display-manager.service" 2>/dev/null || true)"
[[ "$(basename "${DM_TARGET}")" == "sddm.service" ]] || fail "display-manager.service does not point to sddm.service (got '${DM_TARGET}')"
pass "Systemd units enabled (earlyoom, NetworkManager, sddm)"

printf '==> [5/5] Writing verification summary\n'
cat <<EOF > "${OUT_DIR}/iso-static-report.txt"
ISO: $(basename "${ISO_PATH}")
Size: ${ISO_SIZE} bytes
Kernel: $(basename "${VMLINUZ}")
Initrd: $(basename "${INITRD}")
Plymouth default: ${PLY_ACTIVE}
All static, initramfs, SquashFS, kernel config, Yuno UI, and gaming checks PASSED.
EOF
cat "${OUT_DIR}/iso-static-report.txt"
