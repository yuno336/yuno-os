#!/usr/bin/env bash
# Build yuno-tuning, yuno-plasma-ui, yuno-raye-theme, and plymouth-theme-yuno .debs into dist/.
# Fetches pinned Raye-Linux/theme assets and renders Yuno logo + Plymouth sprites cleanly
# inside work/ so generated binaries are never committed to git (AGENTS.md).
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist"
WORK_DIR="${SCRIPT_DIR}/work"
RAYE_REPO_URL="${RAYE_REPO_URL:-https://github.com/Raye-Linux/theme.git}"
RAYE_COMMIT="${RAYE_COMMIT:-18a7a9820d635df6eff5ee88123afcc9a1e17e8e}"
RAYE_DIR="${WORK_DIR}/raye-theme"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Build all Yuno OS desktop & theme Debian packages into dist/.

Options:
  --out <dir>       Output directory for .deb files (default: ${OUT_DIR})
  --raye-dir <dir>  Pre-cloned Raye-Linux/theme checkout (optional)
  --dry-run         Print actions without building .deb files
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out)
      OUT_DIR="${2:?Missing value for --out}"
      shift 2
      ;;
    --raye-dir)
      RAYE_DIR="${2:?Missing value for --raye-dir}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

run_cmd() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

if [[ "${DRY_RUN}" -eq 0 ]]; then
  for tool in dpkg-deb git python3; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
      printf 'Error: required tool not found: %s\n' "${tool}" >&2
      exit 1
    fi
  done
fi

run_cmd mkdir -p "${OUT_DIR}" "${WORK_DIR}"

# 1. Fetch pinned Raye-Linux/theme if not already present
if [[ ! -d "${RAYE_DIR}/.git" && ! -d "${RAYE_DIR}/desktoptheme" ]]; then
  printf '==> Cloning Raye-Linux/theme (%s)\n' "${RAYE_COMMIT}"
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] git clone %s %s && checkout %s\n' "${RAYE_REPO_URL}" "${RAYE_DIR}" "${RAYE_COMMIT}"
  else
    git init "${RAYE_DIR}"
    git -C "${RAYE_DIR}" remote add origin "${RAYE_REPO_URL}"
    git -C "${RAYE_DIR}" fetch --depth=1 origin "${RAYE_COMMIT}"
    git -C "${RAYE_DIR}" checkout -f FETCH_HEAD
  fi
fi

# 2. Stage packages cleanly into work/ and render generated PNG assets there
STAGE_RAYE="${WORK_DIR}/stage-yuno-raye-theme"
STAGE_PLYMOUTH="${WORK_DIR}/stage-plymouth-theme-yuno"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  rm -rf "${STAGE_RAYE}" "${STAGE_PLYMOUTH}"
  mkdir -p "${STAGE_RAYE}/usr/share/color-schemes" \
    "${STAGE_RAYE}/usr/share/plasma/desktoptheme" \
    "${STAGE_RAYE}/usr/share/icons" \
    "${STAGE_RAYE}/usr/share/sounds" \
    "${STAGE_RAYE}/usr/share/wallpapers" \
    "${STAGE_RAYE}/usr/share/konsole" \
    "${STAGE_RAYE}/usr/share/org.kde.syntax-highlighting/themes" \
    "${STAGE_RAYE}/usr/share/kwin/effects" \
    "${STAGE_RAYE}/boot/grub/themes/yuno/icons" \
    "${STAGE_RAYE}/etc/xdg"

  # Pure Raye visual assets (no KDE/Qt C++ binaries)
  cp -a "${RAYE_DIR}/colors/RayeNight.colors" "${RAYE_DIR}/colors/RayeDay.colors" "${STAGE_RAYE}/usr/share/color-schemes/"
  cp -a "${RAYE_DIR}/colors/editor/"*.theme "${STAGE_RAYE}/usr/share/org.kde.syntax-highlighting/themes/"
  cp -a "${RAYE_DIR}/desktoptheme/raye" "${STAGE_RAYE}/usr/share/plasma/desktoptheme/"
  cp -a "${RAYE_DIR}/icons/Raye" "${RAYE_DIR}/icons/Raye-Dark" "${STAGE_RAYE}/usr/share/icons/"
  cp -a "${RAYE_DIR}/cursors/Raye" "${STAGE_RAYE}/usr/share/icons/"
  cp -a "${RAYE_DIR}/sounds/raye" "${STAGE_RAYE}/usr/share/sounds/"
  cp -a "${RAYE_DIR}/wallpaper/Raye" "${RAYE_DIR}/wallpaper/Raye-Strata" "${RAYE_DIR}/wallpaper/Raye-Lumen" "${STAGE_RAYE}/usr/share/wallpapers/"
  cp -a "${RAYE_DIR}/konsole/"* "${STAGE_RAYE}/usr/share/konsole/"
  cp -a "${RAYE_DIR}/kwin/effects/raye_windows" "${RAYE_DIR}/kwin/effects/raye_popups" "${RAYE_DIR}/kwin/effects/raye_maximize" "${STAGE_RAYE}/usr/share/kwin/effects/"
  cp -a "${RAYE_DIR}/grub/raye/"*.png "${STAGE_RAYE}/boot/grub/themes/yuno/"
  cp -a "${RAYE_DIR}/grub/raye/icons/"* "${STAGE_RAYE}/boot/grub/themes/yuno/icons/"
  cp -a "${RAYE_DIR}/config/gtk-3.0" "${RAYE_DIR}/config/gtk-4.0" "${RAYE_DIR}/config/kwinrulesrc" "${RAYE_DIR}/config/plasmaparc" "${STAGE_RAYE}/etc/xdg/"

  # Overlay Yuno-specific branding, Splash, centered taskbar layout, and Plasma 6.3 configs
  cp -a "${SCRIPT_DIR}/yuno-raye-theme/." "${STAGE_RAYE}/"
  cp -a "${SCRIPT_DIR}/plymouth-theme-yuno/." "${STAGE_PLYMOUTH}/"
fi

printf '==> Generating Yuno logo & Plymouth sprite assets\n'
run_cmd python3 "${REPO_ROOT}/scripts/generate-yuno-assets.py" \
  --raye-out "${STAGE_RAYE}" \
  --plymouth-out "${STAGE_PLYMOUTH}/usr/share/plymouth/themes/yuno"

# 3. Stage & build yuno-tuning and yuno-plasma-ui
chmod_if_exists() {
  if [[ -e "$1" ]]; then
    run_cmd chmod "$2" "$1"
  fi
}

chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/DEBIAN/postinst" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/usr/bin/yuno-prime-run" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/usr/bin/yuno-game-launch" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/etc/xdg/plasma-workspace/env/05-yuno-gpu.sh" 0755

for pkg in yuno-tuning yuno-plasma-ui; do
  pkg_dir="${SCRIPT_DIR}/${pkg}"
  out_deb="${OUT_DIR}/${pkg}.deb"
  printf '==> Building %s -> %s\n' "${pkg}" "${out_deb}"
  run_cmd dpkg-deb --root-owner-group --build "${pkg_dir}" "${out_deb}"
done

# 4. Build yuno-raye-theme & plymouth-theme-yuno from staged work dirs
if [[ "${DRY_RUN}" -eq 0 ]]; then
  chmod 0755 "${STAGE_RAYE}/DEBIAN/postinst"
  chmod 0755 "${STAGE_RAYE}/etc/xdg/plasma-workspace/env/10-yuno-lookandfeel.sh"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/postinst"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/prerm"
fi
printf '==> Building yuno-raye-theme -> %s/yuno-raye-theme.deb\n' "${OUT_DIR}"
run_cmd dpkg-deb --root-owner-group --build "${STAGE_RAYE}" "${OUT_DIR}/yuno-raye-theme.deb"

printf '==> Building plymouth-theme-yuno -> %s/plymouth-theme-yuno.deb\n' "${OUT_DIR}"
run_cmd dpkg-deb --root-owner-group --build "${STAGE_PLYMOUTH}" "${OUT_DIR}/plymouth-theme-yuno.deb"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  printf '==> Built desktop packages in %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
fi
