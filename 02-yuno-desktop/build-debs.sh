#!/usr/bin/env bash
# Build yuno-tuning, yuno-plasma-ui, yuno-theme, yuno-style, yuno-shell, and plymouth-theme-yuno .debs into dist/.
# Ports QML/Shell plasmoids (Start, Taskbar, QuickSettings, Clock, Devices, TouchKeyboard),
# QStyle + KDecoration3 window borders, SDDM, Lockscreen, KWin effects/TabBox/Snap/LaunchFeedback,
# icons, cursors, sounds, colors, and fonts from upstream visual sources, rebrands everything cleanly
# to Yuno OS, and layers custom Yuno 4K wallpapers + Windows-to-YUNO Plymouth morph animations.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist"
WORK_DIR="${SCRIPT_DIR}/work"
UPSTREAM_REPO_URL="${UPSTREAM_REPO_URL:-https://github.com/Raye-Linux/theme.git}"
UPSTREAM_COMMIT="${UPSTREAM_COMMIT:-18a7a9820d635df6eff5ee88123afcc9a1e17e8e}"
UPSTREAM_DIR="${WORK_DIR}/upstream-theme"
PORTED_DIR="${WORK_DIR}/ported-theme"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Build all Yuno OS desktop, shell, style, theme & Plymouth Debian packages into dist/.

Options:
  --out <dir>            Output directory for .deb files (default: ${OUT_DIR})
  --upstream-dir <dir>   Pre-cloned upstream visual asset checkout (optional)
  --dry-run              Print actions without building .deb files
  -h, --help             Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out)
      OUT_DIR="${2:?Missing value for --out}"
      shift 2
      ;;
    --upstream-dir|--raye-dir)
      UPSTREAM_DIR="${2:?Missing value for --upstream-dir}"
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
  for tool in dpkg-deb dpkg-shlibdeps cmake ninja git python3; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
      printf 'Error: required tool not found: %s\n' "${tool}" >&2
      exit 1
    fi
  done
fi

run_cmd mkdir -p "${OUT_DIR}" "${WORK_DIR}"

# 1. Fetch pinned upstream UI sources into temporary work dir
if [[ ! -d "${UPSTREAM_DIR}/.git" && ! -d "${UPSTREAM_DIR}/desktoptheme" ]]; then
  printf '==> Fetching upstream UI reference (%s)\n' "${UPSTREAM_COMMIT}"
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] git clone %s %s && checkout %s\n' "${UPSTREAM_REPO_URL}" "${UPSTREAM_DIR}" "${UPSTREAM_COMMIT}"
  else
    git init "${UPSTREAM_DIR}"
    git -C "${UPSTREAM_DIR}" remote add origin "${UPSTREAM_REPO_URL}"
    git -C "${UPSTREAM_DIR}" fetch --depth=1 origin "${UPSTREAM_COMMIT}"
    git -C "${UPSTREAM_DIR}" checkout -f FETCH_HEAD
  fi
fi

# 2. Port & completely rebrand upstream sources -> Yuno OS (Zero Raye traces)
printf '==> Porting & rebranding UI, Shell & Style trees to Yuno OS\n'
run_cmd python3 "${REPO_ROOT}/scripts/port-raye-ui.py" --src "${UPSTREAM_DIR}" --dst "${PORTED_DIR}"
if [[ "${DRY_RUN}" -eq 0 ]] && command -v msguniq >/dev/null 2>&1; then
  while IFS= read -r -d '' po_file; do
    msguniq --use-first -o "${po_file}" "${po_file}"
  done < <(find "${PORTED_DIR}" -name '*.po' -print0)
fi

STAGE_THEME="${WORK_DIR}/stage-yuno-theme"
STAGE_STYLE="${WORK_DIR}/stage-yuno-style"
STAGE_SHELL="${WORK_DIR}/stage-yuno-shell"
STAGE_PLYMOUTH="${WORK_DIR}/stage-plymouth-theme-yuno"
STAGE_PLASMA_UI="${WORK_DIR}/stage-yuno-plasma-ui"
BUILD_ROOT="${WORK_DIR}/cmake-build"

gen_shlibdeps() {
  local stage_dir="$1"
  local tmp_shlib
  tmp_shlib="$(mktemp -d)"
  mkdir -p "${tmp_shlib}/debian"
  printf 'Source: yuno-pkg\n\nPackage: yuno-pkg\nArchitecture: amd64\n' > "${tmp_shlib}/debian/control"
  local bins=()
  while IFS= read -r -d '' f; do
    if head -c 4 "${f}" 2>/dev/null | grep -q $'^\x7fELF'; then
      bins+=("${f}")
    fi
  done < <(find "${stage_dir}" -type f -print0)
  local deps=""
  if (( ${#bins[@]} > 0 )); then
    (cd "${tmp_shlib}" && dpkg-shlibdeps -O --ignore-missing-info -e "${bins[@]}") > "${tmp_shlib}/out" 2>"${tmp_shlib}/err" || cat "${tmp_shlib}/err" >&2
    deps="$(sed -n 's/^shlibs:Depends=//p' "${tmp_shlib}/out")"
  fi
  rm -rf "${tmp_shlib}"
  printf '%s' "${deps}"
}

build_cmake_tree() {
  local name="$1"
  local src_dir="$2"
  local destdir="$3"
  local extra_flags="${4:-}"
  local bdir="${BUILD_ROOT}/${name}"
  printf '==> Compiling CMake tree: %s\n' "${name}"
  rm -rf "${bdir}"
  cmake -G Ninja -S "${src_dir}" -B "${bdir}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DBUILD_TESTING=OFF \
    ${extra_flags}
  cmake --build "${bdir}" --parallel "$(nproc)"
  DESTDIR="${destdir}" cmake --install "${bdir}"
}

if [[ "${DRY_RUN}" -eq 0 ]]; then
  rm -rf "${STAGE_THEME}" "${STAGE_STYLE}" "${STAGE_SHELL}" "${STAGE_PLYMOUTH}" "${STAGE_PLASMA_UI}" "${BUILD_ROOT}"
  DEB_ARCH="$(dpkg --print-architecture)"

  # 3. Compile yuno-style (qml/ org.yuno.ui + org.yuno.ui.effects, style/ yuno6 + KDecoration3)
  mkdir -p "${STAGE_STYLE}/DEBIAN"
  build_cmake_tree "qml" "${PORTED_DIR}/qml" "${STAGE_STYLE}"
  build_cmake_tree "style" "${PORTED_DIR}/style" "${STAGE_STYLE}"
  STYLE_SHLIBS="$(gen_shlibdeps "${STAGE_STYLE}")"
  cat <<EOF > "${STAGE_STYLE}/DEBIAN/control"
Package: yuno-style
Version: 0.2.0
Section: kde
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: qml6-module-org-kde-kirigami, ${STYLE_SHLIBS}
Description: Yuno OS Qt6 widget style, KDecoration3 window borders & UI effects
 Provides the Yuno Qt6 QStyle, rounded KDecoration3 window borders and
 titlebar buttons, and the org.yuno.ui / org.yuno.ui.effects QML modules.
EOF

  # 4. Compile yuno-shell (org.yuno.shell, plasmoids, desktopmenu, taskbarpins, launchfeedback, polkit-agent)
  mkdir -p "${STAGE_SHELL}/DEBIAN"
  build_cmake_tree "shell" "${PORTED_DIR}/shell" "${STAGE_SHELL}" "-DYUNO_SHELL_SNAP_RELAY=ON"
  build_cmake_tree "launchfeedback" "${PORTED_DIR}/kwin/launchfeedback" "${STAGE_SHELL}"
  build_cmake_tree "polkit" "${PORTED_DIR}/session/polkit" "${STAGE_SHELL}"
  # Clean conflicting cmake system conf/menu duplicates from shell if needed & ensure /etc/xdg placement
  if [[ -d "${STAGE_SHELL}/usr/etc" ]]; then
    mkdir -p "${STAGE_SHELL}/etc"
    cp -a "${STAGE_SHELL}/usr/etc/." "${STAGE_SHELL}/etc/"
    rm -rf "${STAGE_SHELL}/usr/etc"
  fi
  SHELL_SHLIBS="$(gen_shlibdeps "${STAGE_SHELL}")"
  cat <<EOF > "${STAGE_SHELL}/DEBIAN/control"
Package: yuno-shell
Version: 0.2.0
Section: kde
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: plasma-workspace, plasma-desktop, plasma-nm, plasma-pa, bluedevil, powerdevil, libcanberra-pulse, yuno-style, qml6-module-qtcore, qml6-module-org-kde-kirigami, qml6-module-org-kde-bluezqt, qml6-module-org-kde-kitemmodels, qml6-module-org-kde-pipewire, qml6-module-org-kde-layershell, ${SHELL_SHLIBS}
Description: Yuno OS desktop shell plasmoids, Quick Settings, Clock & Taskbar
 Provides org.yuno.start, org.yuno.taskbar, org.yuno.quicksettings, org.yuno.clock,
 org.yuno.devices, org.yuno.touchkeyboard, org.yuno.desktopmenu, org.yuno.taskbarpins,
 yuno-run, yuno-project, yuno-inputpanel, yuno-polkit-agent, and launch feedback.
EOF

  # 5. Stage yuno-theme (lookandfeel Night/Day, desktoptheme, icons, cursors, sounds, SDDM, Lockscreen, KWin, GRUB)
  DEB_MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo 'x86_64-linux-gnu')"
  mkdir -p \
    "${STAGE_THEME}/usr/share/color-schemes" \
    "${STAGE_THEME}/usr/share/plasma/desktoptheme" \
    "${STAGE_THEME}/usr/share/plasma/look-and-feel" \
    "${STAGE_THEME}/usr/share/icons/Yuno" \
    "${STAGE_THEME}/usr/share/icons/Yuno-Dark" \
    "${STAGE_THEME}/usr/share/sounds/yuno" \
    "${STAGE_THEME}/usr/share/wallpapers/Yuno/contents/images" \
    "${STAGE_THEME}/usr/share/wallpapers/Yuno-Strata" \
    "${STAGE_THEME}/usr/share/wallpapers/Yuno-Lumen" \
    "${STAGE_THEME}/usr/share/konsole" \
    "${STAGE_THEME}/usr/share/org.kde.syntax-highlighting/themes" \
    "${STAGE_THEME}/usr/share/kwin-wayland/effects" \
    "${STAGE_THEME}/usr/share/kwin-wayland/scripts/yuno_openmaximized" \
    "${STAGE_THEME}/usr/share/kwin-wayland/tabbox/yuno" \
    "${STAGE_THEME}/usr/share/yuno/kwin" \
    "${STAGE_THEME}/usr/share/yuno/signin/icons" \
    "${STAGE_THEME}/usr/lib/${DEB_MULTIARCH}/qt6/qml/org/yuno/signin" \
    "${STAGE_THEME}/usr/share/sddm/themes/yuno" \
    "${STAGE_THEME}/usr/libexec" \
    "${STAGE_THEME}/boot/grub/themes/yuno/icons" \
    "${STAGE_THEME}/boot/grub/themes/yuno/fonts" \
    "${STAGE_THEME}/etc/fonts/conf.d" \
    "${STAGE_THEME}/etc/xdg/autostart" \
    "${STAGE_THEME}/etc/xdg/plasma-workspace/env"

  # Colors & Syntax Highlighting
  cp -a "${PORTED_DIR}/colors/YunoNight.colors" "${STAGE_THEME}/usr/share/color-schemes/YunoNight.colors"
  cp -a "${PORTED_DIR}/colors/YunoDay.colors" "${STAGE_THEME}/usr/share/color-schemes/YunoDay.colors"
  cp -a "${PORTED_DIR}/colors/editor/YunoNight.theme" "${STAGE_THEME}/usr/share/org.kde.syntax-highlighting/themes/YunoNight.theme"
  cp -a "${PORTED_DIR}/colors/editor/YunoDay.theme" "${STAGE_THEME}/usr/share/org.kde.syntax-highlighting/themes/YunoDay.theme"

  # Plasma Desktop Theme & LookAndFeel (Night + Day)
  cp -a "${PORTED_DIR}/desktoptheme/yuno/." "${STAGE_THEME}/usr/share/plasma/desktoptheme/yuno/"
  cp -a "${PORTED_DIR}/lookandfeel/org.yuno.night.desktop" "${STAGE_THEME}/usr/share/plasma/look-and-feel/"
  if [[ -d "${PORTED_DIR}/lookandfeel/org.yuno.day.desktop" ]]; then
    cp -a "${PORTED_DIR}/lookandfeel/org.yuno.day.desktop" "${STAGE_THEME}/usr/share/plasma/look-and-feel/"
    for sub in splash logout; do
      if [[ -L "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/${sub}" ]]; then
        rm -f "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/${sub}"
        cp -a "${PORTED_DIR}/lookandfeel/org.yuno.night.desktop/contents/${sub}" \
          "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/${sub}"
      fi
    done
  fi

  # Icons & Cursors
  cp -a "${PORTED_DIR}/icons/Yuno/." "${STAGE_THEME}/usr/share/icons/Yuno/"
  cp -a "${PORTED_DIR}/icons/Yuno-Dark/." "${STAGE_THEME}/usr/share/icons/Yuno-Dark/"
  cp -a "${PORTED_DIR}/cursors/Yuno/cursors" "${STAGE_THEME}/usr/share/icons/Yuno/"
  if [[ -f "${PORTED_DIR}/cursors/Yuno/cursor.theme" ]]; then
    cp -a "${PORTED_DIR}/cursors/Yuno/cursor.theme" "${STAGE_THEME}/usr/share/icons/Yuno/cursor.theme"
  fi
  if [[ -d "${PORTED_DIR}/cursors/Yuno-Dark/cursors" ]]; then
    cp -a "${PORTED_DIR}/cursors/Yuno-Dark/cursors" "${STAGE_THEME}/usr/share/icons/Yuno-Dark/"
  fi

  # Sounds & Secondary Wallpapers
  cp -a "${PORTED_DIR}/sounds/yuno/." "${STAGE_THEME}/usr/share/sounds/yuno/"
  cp -a "${PORTED_DIR}/wallpaper/Yuno-Strata/." "${STAGE_THEME}/usr/share/wallpapers/Yuno-Strata/"
  cp -a "${PORTED_DIR}/wallpaper/Yuno-Lumen/." "${STAGE_THEME}/usr/share/wallpapers/Yuno-Lumen/"

  # Konsole
  cp -a "${PORTED_DIR}/konsole/konsolerc" "${STAGE_THEME}/etc/xdg/konsolerc"
  cp -a "${PORTED_DIR}/konsole/Yuno.profile" "${STAGE_THEME}/usr/share/konsole/Yuno.profile"
  cp -a "${PORTED_DIR}/konsole/YunoNight.colorscheme" "${STAGE_THEME}/usr/share/konsole/YunoNight.colorscheme"
  cp -a "${PORTED_DIR}/konsole/YunoDay.colorscheme" "${STAGE_THEME}/usr/share/konsole/YunoDay.colorscheme"

  # Sign-in QML module, icons, SDDM, Lockscreen
  cp -a "${PORTED_DIR}/signin/org/yuno/signin/qmldir" \
    "${PORTED_DIR}/signin/org/yuno/signin/"*.qml \
    "${STAGE_THEME}/usr/lib/${DEB_MULTIARCH}/qt6/qml/org/yuno/signin/"
  cp -a "${PORTED_DIR}/assets/signin/icons/"*.svg "${STAGE_THEME}/usr/share/yuno/signin/icons/"
  cp -a "${PORTED_DIR}/sddm/yuno/"*.qml "${PORTED_DIR}/sddm/yuno/"*.js \
    "${PORTED_DIR}/sddm/yuno/theme.conf" "${PORTED_DIR}/sddm/yuno/metadata.desktop" \
    "${STAGE_THEME}/usr/share/sddm/themes/yuno/"

  for lnf in org.yuno.night.desktop org.yuno.day.desktop; do
    LNF_DIR="${STAGE_THEME}/usr/share/plasma/look-and-feel/${lnf}/contents"
    [[ -d "${LNF_DIR}" ]] || continue
    mkdir -p "${LNF_DIR}/lockscreen" "${LNF_DIR}/layouts"
    cp -a "${PORTED_DIR}/lockscreen/"*.qml "${PORTED_DIR}/lockscreen/"*.js \
      "${PORTED_DIR}/lockscreen/config.xml" "${LNF_DIR}/lockscreen/"
  done

  # KWin JS Effects & OpenMaximized (Wayland + fallback outline)
  cp -a "${PORTED_DIR}/kwin/effects/yuno_windows" "${STAGE_THEME}/usr/share/kwin-wayland/effects/yuno_windows"
  cp -a "${PORTED_DIR}/kwin/effects/yuno_popups" "${STAGE_THEME}/usr/share/kwin-wayland/effects/yuno_popups"
  cp -a "${PORTED_DIR}/kwin/effects/yuno_maximize" "${STAGE_THEME}/usr/share/kwin-wayland/effects/yuno_maximize"
  cp -a "${PORTED_DIR}/shell/openmaximized/kwin/." "${STAGE_THEME}/usr/share/kwin-wayland/scripts/yuno_openmaximized/"

  # Session tray defaults & first login scripts
  if [[ -f "${PORTED_DIR}/session/yuno-tray-defaults" ]]; then
    install -m755 "${PORTED_DIR}/session/yuno-tray-defaults" "${STAGE_THEME}/usr/libexec/yuno-tray-defaults"
  fi
  if [[ -f "${PORTED_DIR}/session/yuno-tray-defaults.desktop" ]]; then
    cp -a "${PORTED_DIR}/session/yuno-tray-defaults.desktop" "${STAGE_THEME}/etc/xdg/autostart/"
  fi

  # GRUB binary widgets & fonts
  cp -a "${PORTED_DIR}/grub/yuno/"*.png "${STAGE_THEME}/boot/grub/themes/yuno/"
  cp -a "${PORTED_DIR}/grub/yuno/icons/"* "${STAGE_THEME}/boot/grub/themes/yuno/icons/"
  if command -v grub-mkfont >/dev/null 2>&1 && [[ -f /usr/share/fonts/opentype/inter/Inter-Regular.otf ]]; then
    grub-mkfont -s 20 -o "${STAGE_THEME}/boot/grub/themes/yuno/fonts/inter-regular-20.pf2" \
      /usr/share/fonts/opentype/inter/Inter-Regular.otf
    grub-mkfont -n "Inter SemiBold" -s 20 -o "${STAGE_THEME}/boot/grub/themes/yuno/fonts/inter-semibold-20.pf2" \
      /usr/share/fonts/opentype/inter/Inter-SemiBold.otf
  fi

  # GTK, KWin rules, Plasmaparc, Fontconfig
  cp -a "${PORTED_DIR}/config/gtk-3.0" "${PORTED_DIR}/config/gtk-4.0" \
    "${PORTED_DIR}/config/kwinrulesrc" "${PORTED_DIR}/config/plasmaparc" "${STAGE_THEME}/etc/xdg/"
  cp -a "${PORTED_DIR}/config/fonts/50-yuno-fonts.conf" "${STAGE_THEME}/etc/fonts/conf.d/50-yuno-fonts.conf"

  # Primary Yuno wallpaper metadata
  cat <<'EOF' > "${STAGE_THEME}/usr/share/wallpapers/Yuno/metadata.json"
{
    "KPackageStructure": "Plasma/Wallpaper",
    "KPlugin": {
        "Authors": [ { "Name": "Yuno OS" } ],
        "Id": "Yuno",
        "License": "GPL-3.0-or-later",
        "Name": "Yuno Night"
    }
}
EOF

  # Overlay Yuno-specific configs, LookAndFeel defaults, layout.js & Plymouth scripts
  cp -a "${SCRIPT_DIR}/yuno-theme/." "${STAGE_THEME}/"
  if [[ -d "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents" ]]; then
    cp -a "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/layouts/." \
      "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/layouts/"
    cp -a "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/defaults" \
      "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/defaults"
    sed -i 's/YunoNight/YunoDay/g; s/org\.yuno\.night\.desktop/org.yuno.day.desktop/g' \
      "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/defaults"
  fi
  cp -a "${SCRIPT_DIR}/plymouth-theme-yuno/." "${STAGE_PLYMOUTH}/"
fi

printf '==> Generating Yuno icons, custom 4K wallpapers, SDDM/Lockscreen backdrops & Plymouth morph sprites\n'
run_cmd python3 "${REPO_ROOT}/scripts/generate-yuno-assets.py" \
  --theme-out "${STAGE_THEME}" \
  --plymouth-out "${STAGE_PLYMOUTH}/usr/share/plymouth/themes/yuno"

# 6. Build yuno-tuning & yuno-plasma-ui metapackage (clean, without legacy conflicting org.yuno.shell dummy)
chmod_if_exists() {
  if [[ -e "$1" ]]; then
    run_cmd chmod "$2" "$1"
  fi
}

chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/DEBIAN/postinst" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/usr/bin/yuno-prime-run" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/usr/bin/yuno-game-launch" 0755
chmod_if_exists "${SCRIPT_DIR}/yuno-tuning/etc/xdg/plasma-workspace/env/05-yuno-gpu.sh" 0755

printf '==> Building yuno-tuning -> %s/yuno-tuning.deb\n' "${OUT_DIR}"
run_cmd dpkg-deb --root-owner-group --build "${SCRIPT_DIR}/yuno-tuning" "${OUT_DIR}/yuno-tuning.deb"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  mkdir -p "${STAGE_PLASMA_UI}/DEBIAN"
  cp -a "${SCRIPT_DIR}/yuno-plasma-ui/DEBIAN/control" "${STAGE_PLASMA_UI}/DEBIAN/control"
  printf '==> Building yuno-plasma-ui -> %s/yuno-plasma-ui.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_PLASMA_UI}" "${OUT_DIR}/yuno-plasma-ui.deb"

  chmod 0755 "${STAGE_THEME}/DEBIAN/postinst"
  chmod 0755 "${STAGE_THEME}/etc/xdg/plasma-workspace/env/10-yuno-lookandfeel.sh"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/postinst"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/prerm"

  printf '==> Building yuno-style -> %s/yuno-style.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_STYLE}" "${OUT_DIR}/yuno-style.deb"

  printf '==> Building yuno-shell -> %s/yuno-shell.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_SHELL}" "${OUT_DIR}/yuno-shell.deb"

  printf '==> Building yuno-theme -> %s/yuno-theme.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_THEME}" "${OUT_DIR}/yuno-theme.deb"

  printf '==> Building plymouth-theme-yuno -> %s/plymouth-theme-yuno.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_PLYMOUTH}" "${OUT_DIR}/plymouth-theme-yuno.deb"

  printf '==> Built desktop packages in %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
fi
