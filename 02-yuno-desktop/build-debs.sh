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
ARCHIVE_REPO_URL="${ARCHIVE_REPO_URL:-https://github.com/Raye-Linux/archive.git}"
ARCHIVE_COMMIT="${ARCHIVE_COMMIT:-7b95801b70c2fb189455f085976f80ca073e36b4}"
ARCHIVE_UPSTREAM_DIR="${WORK_DIR}/upstream-archive"
ARCHIVE_PORTED_DIR="${WORK_DIR}/ported-archive"
FILES_REPO_URL="${FILES_REPO_URL:-https://github.com/Raye-Linux/files.git}"
FILES_COMMIT="${FILES_COMMIT:-ec7740aaa74386ebbf99dd43b2012f538963292b}"
FILES_UPSTREAM_DIR="${WORK_DIR}/upstream-files"
FILES_PORTED_DIR="${WORK_DIR}/ported-files"
SETTINGS_REPO_URL="${SETTINGS_REPO_URL:-https://github.com/Raye-Linux/settings.git}"
SETTINGS_COMMIT="${SETTINGS_COMMIT:-54a270cc06d217185423a2fba04594ffe387d14c}"
SETTINGS_UPSTREAM_DIR="${WORK_DIR}/upstream-settings"
SETTINGS_PORTED_DIR="${WORK_DIR}/ported-settings"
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
if [[ -d "${SCRIPT_DIR}/overlays/theme" ]]; then
  printf '==> Applying Yuno Win10 theme, shell & style overlays\n'
  run_cmd cp -a --remove-destination "${SCRIPT_DIR}/overlays/theme/." "${PORTED_DIR}/"
fi
if [[ "${DRY_RUN}" -eq 0 ]] && command -v msguniq >/dev/null 2>&1; then
  while IFS= read -r -d '' po_file; do
    msguniq --use-first -o "${po_file}" "${po_file}"
  done < <(find "${PORTED_DIR}" -name '*.po' -print0)
fi

STAGE_THEME="${WORK_DIR}/stage-yuno-theme"
STAGE_STYLE="${WORK_DIR}/stage-yuno-style"
STAGE_SHELL="${WORK_DIR}/stage-yuno-shell"
STAGE_ARCHIVE="${WORK_DIR}/stage-yuno-archive"
STAGE_FILES="${WORK_DIR}/stage-yuno-files"
STAGE_SETTINGS="${WORK_DIR}/stage-yuno-settings"
STAGE_TASKMGR="${WORK_DIR}/stage-yuno-taskmanager"
STAGE_DISKMGR="${WORK_DIR}/stage-yuno-diskmanager"
STAGE_PLYMOUTH="${WORK_DIR}/stage-plymouth-theme-yuno"
STAGE_PLASMA_UI="${WORK_DIR}/stage-yuno-plasma-ui"
BUILD_ROOT="${WORK_DIR}/cmake-build"

fetch_pinned_repo() {
  local url="$1" commit="$2" dest="$3"
  if [[ ! -d "${dest}/.git" && ! -f "${dest}/CMakeLists.txt" ]]; then
    printf '==> Fetching upstream ref %s (%s)\n' "${url}" "${commit}"
    git init "${dest}"
    git -C "${dest}" remote add origin "${url}"
    git -C "${dest}" fetch --depth=1 origin "${commit}"
    git -C "${dest}" checkout -f FETCH_HEAD
  fi
}

dedup_po_files() {
  local root="$1"
  if command -v msguniq >/dev/null 2>&1; then
    while IFS= read -r -d '' po_file; do
      if ! msguniq --use-first -o "${po_file}" "${po_file}" 2>/dev/null; then
        printf '==> Skipping malformed PO file: %s\n' "${po_file}" >&2
        rm -f "${po_file}"
      fi
    done < <(find "${root}" -name '*.po' -print0)
  fi
}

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
  rm -rf "${STAGE_THEME}" "${STAGE_STYLE}" "${STAGE_SHELL}" "${STAGE_ARCHIVE}" "${STAGE_FILES}" "${STAGE_SETTINGS}" "${STAGE_TASKMGR}" "${STAGE_DISKMGR}" "${STAGE_PLYMOUTH}" "${STAGE_PLASMA_UI}" "${BUILD_ROOT}"
  DEB_ARCH="$(dpkg --print-architecture)"
  DEB_MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo 'x86_64-linux-gnu')"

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
  # Redirect Plasma's org.kde.plasma.workspace.osd (6.4+) and
  # shells/org.kde.plasma.desktop/contents/osd (6.3) to Yuno's Win10 OSD.
  OSD_DEST="/usr/lib/${DEB_MULTIARCH}/qt6/qml/org/kde/plasma/workspace/osd"
  SHELL_OSD_DEST="/usr/share/plasma/shells/org.kde.plasma.desktop/contents/osd"
  if [[ -f "${STAGE_SHELL}/usr/share/yuno/shell/osd/Osd.qml" && -f "${STAGE_SHELL}/usr/share/yuno/shell/osd/OsdItem.qml" && -f "${STAGE_SHELL}/usr/share/yuno/shell/osd/qmldir" ]]; then
    mkdir -p "${STAGE_SHELL}${OSD_DEST}" "${STAGE_SHELL}${SHELL_OSD_DEST}"
    for f in qmldir Osd.qml OsdItem.qml; do
      ln -sf "/usr/share/yuno/shell/osd/${f}" "${STAGE_SHELL}${OSD_DEST}/${f}"
    done
    for f in Osd.qml OsdItem.qml; do
      cp -a "${STAGE_SHELL}/usr/share/yuno/shell/osd/${f}" "${STAGE_SHELL}${SHELL_OSD_DEST}/${f}"
    done
    cat <<EOF > "${STAGE_SHELL}/DEBIAN/preinst"
#!/bin/sh
set -e
QML="${OSD_DEST}"
SHELL_OSD="${SHELL_OSD_DEST}"
case "\${1:-}" in
  install|upgrade)
    for f in qmldir Osd.qml OsdItem.qml; do
      if [ -z "\$(dpkg-divert --listpackage "\$QML/\$f" 2>/dev/null || true)" ]; then
        dpkg-divert --package yuno-shell --add --rename --divert "\$QML/\$f.plasma" "\$QML/\$f"
      fi
    done
    for f in Osd.qml OsdItem.qml; do
      if [ -z "\$(dpkg-divert --listpackage "\$SHELL_OSD/\$f" 2>/dev/null || true)" ]; then
        dpkg-divert --package yuno-shell --add --rename --divert "\$SHELL_OSD/\$f.plasma" "\$SHELL_OSD/\$f"
      fi
    done
    ;;
esac
exit 0
EOF
    cat <<EOF > "${STAGE_SHELL}/DEBIAN/postrm"
#!/bin/sh
set -e
QML="${OSD_DEST}"
SHELL_OSD="${SHELL_OSD_DEST}"
case "\${1:-}" in
  remove|purge|disappear|abort-install)
    for f in qmldir Osd.qml OsdItem.qml; do
      if [ "\$(dpkg-divert --listpackage "\$QML/\$f" 2>/dev/null || true)" = "yuno-shell" ]; then
        dpkg-divert --package yuno-shell --remove --rename --divert "\$QML/\$f.plasma" "\$QML/\$f"
      fi
    done
    for f in Osd.qml OsdItem.qml; do
      if [ "\$(dpkg-divert --listpackage "\$SHELL_OSD/\$f" 2>/dev/null || true)" = "yuno-shell" ]; then
        dpkg-divert --package yuno-shell --remove --rename --divert "\$SHELL_OSD/\$f.plasma" "\$SHELL_OSD/\$f"
      fi
    done
    ;;
esac
exit 0
EOF
    chmod 0755 "${STAGE_SHELL}/DEBIAN/preinst" "${STAGE_SHELL}/DEBIAN/postrm"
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

  # 4b. Compile yuno-archive (libyuno-archive.so.0 + headers into container /usr for yuno-files)
  fetch_pinned_repo "${ARCHIVE_REPO_URL}" "${ARCHIVE_COMMIT}" "${ARCHIVE_UPSTREAM_DIR}"
  python3 "${REPO_ROOT}/scripts/port-raye-apps.py" --target archive --src "${ARCHIVE_UPSTREAM_DIR}" --dst "${ARCHIVE_PORTED_DIR}"
  mkdir -p "${STAGE_ARCHIVE}/DEBIAN"
  build_cmake_tree "archive" "${ARCHIVE_PORTED_DIR}" "${STAGE_ARCHIVE}"
  # Also install yuno-archive dev headers + library into build container /usr so pkg-config finds it when compiling yuno-files
  cmake --install "${BUILD_ROOT}/archive"
  ldconfig
  ARCHIVE_SHLIBS="$(gen_shlibdeps "${STAGE_ARCHIVE}")"
  cat <<'EOF' > "${STAGE_ARCHIVE}/DEBIAN/postinst"
#!/bin/sh
set -e
ldconfig || true
EOF
  chmod 0755 "${STAGE_ARCHIVE}/DEBIAN/postinst"
  cat <<EOF > "${STAGE_ARCHIVE}/DEBIAN/control"
Package: yuno-archive
Version: 0.5.0
Section: libs
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: ${ARCHIVE_SHLIBS}
Description: Yuno OS archive engine library and CLI
 Supports zip, 7z, rar, tar, zstd, lz4, and brotli archives in Yuno Explorer.
EOF

  # 4c. Compile yuno-files (Yuno Explorer, replacing Dolphin cleanly)
  fetch_pinned_repo "${FILES_REPO_URL}" "${FILES_COMMIT}" "${FILES_UPSTREAM_DIR}"
  python3 "${REPO_ROOT}/scripts/port-raye-apps.py" --target files --src "${FILES_UPSTREAM_DIR}" --dst "${FILES_PORTED_DIR}"
  if [[ -d "${SCRIPT_DIR}/overlays/files" ]]; then
    printf '==> Applying Yuno Win10 Explorer overlays\n'
    cp -a --remove-destination "${SCRIPT_DIR}/overlays/files/." "${FILES_PORTED_DIR}/"
  fi
  dedup_po_files "${FILES_PORTED_DIR}"
  mkdir -p "${STAGE_FILES}/DEBIAN"
  build_cmake_tree "files" "${FILES_PORTED_DIR}" "${STAGE_FILES}" "-DCMAKE_DISABLE_FIND_PACKAGE_KF6DocTools=ON"
  rm -f "${STAGE_FILES}/usr/share/dbus-1/interfaces/org.freedesktop.FileManager1.xml"
  if [[ -d "${STAGE_FILES}/usr/etc" ]]; then
    mkdir -p "${STAGE_FILES}/etc"
    cp -a "${STAGE_FILES}/usr/etc/." "${STAGE_FILES}/etc/"
    rm -rf "${STAGE_FILES}/usr/etc"
  fi
  FILES_SHLIBS="$(gen_shlibdeps "${STAGE_FILES}")"
  cat <<'EOF' > "${STAGE_FILES}/DEBIAN/postinst"
#!/bin/sh
set -e
ldconfig || true
EOF
  chmod 0755 "${STAGE_FILES}/DEBIAN/postinst"
  cat <<EOF > "${STAGE_FILES}/DEBIAN/control"
Package: yuno-files
Version: 4:25.12.3+yuno1
Section: utils
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: yuno-archive, pkexec, qml6-module-org-kde-kirigami, qml6-module-org-kde-purpose, qml6-module-qtmultimedia, ${FILES_SHLIBS}
Provides: dolphin (= 4:25.12.3+yuno1), dolphin-data (= 4:25.12.3+yuno1)
Conflicts: dolphin, dolphin-data
Replaces: dolphin, dolphin-data
Description: Yuno Explorer file manager
 Yuno OS file manager with Home view, tabs, command bar, preview pane,
 QML pages, file dialog portal, and integrated archive browsing.
EOF

  # 4d. Compile yuno-settings (Yuno Settings app + systemsettings/kcmshell6 relay)
  fetch_pinned_repo "${SETTINGS_REPO_URL}" "${SETTINGS_COMMIT}" "${SETTINGS_UPSTREAM_DIR}"
  python3 "${REPO_ROOT}/scripts/port-raye-apps.py" --target settings --src "${SETTINGS_UPSTREAM_DIR}" --dst "${SETTINGS_PORTED_DIR}"
  if [[ -d "${SCRIPT_DIR}/overlays/settings" ]]; then
    printf '==> Applying Yuno Win10 Settings overlays\n'
    cp -a --remove-destination "${SCRIPT_DIR}/overlays/settings/." "${SETTINGS_PORTED_DIR}/"
  fi
  dedup_po_files "${SETTINGS_PORTED_DIR}"
  mkdir -p "${STAGE_SETTINGS}/DEBIAN"
  build_cmake_tree "settings" "${SETTINGS_PORTED_DIR}" "${STAGE_SETTINGS}"
  if [[ -d "${STAGE_SETTINGS}/usr/etc" ]]; then
    mkdir -p "${STAGE_SETTINGS}/etc"
    cp -a "${STAGE_SETTINGS}/usr/etc/." "${STAGE_SETTINGS}/etc/"
    rm -rf "${STAGE_SETTINGS}/usr/etc"
  fi
  rm -f "${STAGE_SETTINGS}/usr/share/yuno-settings/duxlabs-ppa.asc"
  SETTINGS_SHLIBS="$(gen_shlibdeps "${STAGE_SETTINGS}")"
  for maint in preinst postinst prerm postrm; do
    if [[ -f "${SETTINGS_PORTED_DIR}/debian/yuno-settings.${maint}" ]]; then
      cp "${SETTINGS_PORTED_DIR}/debian/yuno-settings.${maint}" "${STAGE_SETTINGS}/DEBIAN/${maint}"
      if [[ "${maint}" == "postinst" ]]; then
        printf '\nldconfig || true\n' >> "${STAGE_SETTINGS}/DEBIAN/${maint}"
      fi
      chmod 0755 "${STAGE_SETTINGS}/DEBIAN/${maint}"
    fi
  done
  cat <<EOF > "${STAGE_SETTINGS}/DEBIAN/control"
Package: yuno-settings
Version: 0.2.0
Section: kde
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: libnotify-bin, python3, libargon2-1, libpam0g, systemsettings, kde-cli-tools, libkf6kcmutils-bin, qml6-module-org-kde-kirigami, qml6-module-qtquick-layouts, qml6-module-qtquick-controls, qml6-module-qtquick-templates, qml6-module-qtmultimedia, qml6-module-org-kde-kcmutils, qml6-module-org-kde-layershell, bluedevil, plasma-nm, powerdevil, accountsservice, ${SETTINGS_SHLIBS}
Description: Yuno OS system settings application
 Unified Qt/QML settings window for Yuno OS with KRunner integration and
 seamless routing of KDE System Settings modules.
EOF

  # Run built-in QML load smoke test on compiled yuno-settings binary
  QT_QPA_PLATFORM=offscreen "${STAGE_SETTINGS}/usr/bin/yuno-settings" --check-qml

  # 4e. Compile yuno-taskmanager & yuno-diskmanager (Win10 utilities)
  if [[ -f "${SCRIPT_DIR}/yuno-taskmanager/CMakeLists.txt" ]]; then
    mkdir -p "${STAGE_TASKMGR}/DEBIAN"
    build_cmake_tree "taskmanager" "${SCRIPT_DIR}/yuno-taskmanager" "${STAGE_TASKMGR}"
    TASKMGR_SHLIBS="$(gen_shlibdeps "${STAGE_TASKMGR}")"
    cat <<EOF > "${STAGE_TASKMGR}/DEBIAN/control"
Package: yuno-taskmanager
Version: 0.2.0
Section: utils
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: yuno-style, ${TASKMGR_SHLIBS}
Description: Yuno OS Windows 10 style Task Manager
 Multi-tab system monitor with Processes, Performance graphs, Startup apps,
 Users, Details, and systemd Services tabs.
EOF
  fi

  if [[ -f "${SCRIPT_DIR}/yuno-diskmanager/CMakeLists.txt" ]]; then
    mkdir -p "${STAGE_DISKMGR}/DEBIAN"
    build_cmake_tree "diskmanager" "${SCRIPT_DIR}/yuno-diskmanager" "${STAGE_DISKMGR}"
    DISKMGR_SHLIBS="$(gen_shlibdeps "${STAGE_DISKMGR}")"
    cat <<EOF > "${STAGE_DISKMGR}/DEBIAN/control"
Package: yuno-diskmanager
Version: 0.2.0
Section: admin
Priority: optional
Architecture: ${DEB_ARCH}
Maintainer: Yuno OS <noreply@example.invalid>
Depends: yuno-style, util-linux, e2fsprogs, dosfstools, ${DISKMGR_SHLIBS}
Description: Yuno OS Windows 10 style Disk Management utility
 Displays physical disks, partition layout bars, filesystem types, mount
 points, and volume capacity/free space statistics.
EOF
  fi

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
  # Ensure index.theme exposes every real Windows 10 PNG size directory we overlay
  python3 - "${STAGE_THEME}/usr/share/icons" "${SCRIPT_DIR}/win10-app-icons" <<'PY'
import pathlib, re, shutil, sys
root = pathlib.Path(sys.argv[1])
sizes = [16, 22, 24, 32, 48, 64, 128, 256]
cats = ["actions", "apps", "devices", "mimetypes", "places", "status"]
for theme in ("Yuno", "Yuno-Dark"):
    # Plasma resolves desktop IDs, launcher names and window icons separately.
    icons = {
        f"settings-{theme}": ("org.yuno.settings", "systemsettings", "org.kde.systemsettings", "preferences-system"),
        "cmd": ("org.kde.konsole", "org.yuno.terminal-admin", "konsole", "utilities-terminal", "terminal"),
        "taskmgr": ("org.yuno.taskmanager", "utilities-system-monitor", "plasma-systemmonitor", "org.kde.plasma-systemmonitor"),
        "run": ("org.yuno.run", "system-run"),
        "explorer": ("org.kde.dolphin", "dolphin", "file-manager"),
        "dmdskres": ("org.yuno.diskmanager",),
    }
    apps = root / theme / "apps"
    # The ported theme bakes the same glossy rounded plate into each app
    # SVG. Let KDE resolve those names from inherited themes or hicolor.
    # Leave the unrelated Settings page glyphs and application logos alone.
    # KDE also tries category names (e.g. preferences-desktop) before
    # consulting the inherited theme for a more specific application.
    categories = root / theme / "categories"
    for path in (*apps.glob("*/*.svg"), *categories.glob("*/*.svg")):
        if path.is_symlink():
            # Explorer already has native PNGs. Drop stale links to Raye.
            if path.stem in ("org.yuno.files", "system-file-manager"):
                path.unlink()
            continue
        svg = path.read_bytes()
        if b'stop-opacity="0.28"' in svg and svg.count(b'fill="url(#g') >= 2:
            path.unlink()

    # Yuno-specific IDs have no upstream fallback. Use the installed Papirus
    # glyphs for those names, without changing the icons of other applications.
    fallback = {
        "org.yuno.installer": "system-installer", "yuno-installer": "system-installer",
        "org.yuno.store": "gnome-software", "org.yuno.windows": "wine",
        "org.yuno.update": "system-software-update", "yuno-update": "system-software-update",
        "yuno-windows-apps": "wine", "yuno-app-chooser": "application-default-icon",
        "preferences-desktop-emoticons": "preferences-desktop-emoticons",
        "org.kde.plasma.emojier": "preferences-desktop-emoticons",
        "yuno-clock": "gnome-clocks", "yuno-paint": "kolourpaint", "yuno-phone": "kdeconnect",
        "yuno-remote-desktop": "krdc", "yuno-restore": "timeshift", "yuno-scan": "skanpage",
        "yuno-sound-recorder": "audio-recorder", "yuno-system-info": "hardinfo",
    }
    for name, target in fallback.items():
        link = apps / "scalable" / f"{name}.svg"
        if not link.exists() and not link.is_symlink():
            link.symlink_to(f"../../../Papirus/48x48/apps/{target}.svg")

    for source, aliases in icons.items():
        for name in aliases:
            # Remove competing scalable assets and upstream symlinks before writing.
            for ext in ("svg", "svgz", "png"):
                for old in apps.glob(f"*/{name}.{ext}"):
                    old.unlink()
            for size in sizes:
                dest = apps / str(size)
                dest.mkdir(parents=True, exist_ok=True)
                src = dest / "explorer.png" if source == "explorer" else pathlib.Path(sys.argv[2]) / str(size) / f"{source}.png"
                shutil.copyfile(src, dest / f"{name}.png")
    idx = root / theme / "index.theme"
    if not idx.is_file():
        continue
    text = idx.read_text(encoding="utf-8")
    # Allow KDE KIconLoader to resolve our authentic Windows 10 PNG icons (.png first, then .svg).
    if re.search(r"^KDE-Extensions=.*$", text, re.M):
        text = re.sub(r"^KDE-Extensions=.*$", "KDE-Extensions=.png,.svg,.svgz,.xpm", text, flags=re.M)
    else:
        text = re.sub(r"^(\[Icon Theme\]\s*)$", r"\1\nKDE-Extensions=.png,.svg,.svgz,.xpm", text, count=1, flags=re.M)
    # Remove conflicting upstream .svg/.svgz files or symlinks when an authentic Windows 10 .png exists.
    for png in (root / theme).rglob("*.png"):
        for ext in (".svg", ".svgz"):
            dup = png.with_suffix(ext)
            if dup.exists() or dup.is_symlink():
                dup.unlink()
    present = []
    for cat in cats:
        for sz in sizes:
            d = root / theme / cat / str(sz)
            if d.is_dir() and any(d.glob("*.png")):
                present.append((f"{cat}/{sz}", cat.title(), sz))
    m = re.search(r"^Directories=(.*)$", text, re.M)
    if m:
        dirs = [x.strip() for x in m.group(1).split(",") if x.strip()]
        for rel, _, _ in present:
            if rel not in dirs:
                dirs.insert(0, rel)
        text = text[:m.start()] + "Directories=" + ",".join(dirs) + text[m.end():]
    for rel, ctx, sz in present:
        header = f"[{rel}]"
        if header not in text:
            ctx_name = {"Actions":"Actions","Apps":"Applications","Devices":"Devices","Mimetypes":"MimeTypes","Places":"Places","Status":"Status"}[ctx]
            text += f"\n\n{header}\nContext={ctx_name}\nSize={sz}\nType=Fixed\n"
    idx.write_text(text, encoding="utf-8")
PY
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t -f "${STAGE_THEME}/usr/share/icons/Yuno" || true
    gtk-update-icon-cache -q -t -f "${STAGE_THEME}/usr/share/icons/Yuno-Dark" || true
  fi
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
    mkdir -p "${LNF_DIR}/lockscreen" "${LNF_DIR}/layouts" "${LNF_DIR}/osd"
    cp -a "${PORTED_DIR}/lockscreen/"*.qml "${PORTED_DIR}/lockscreen/"*.js \
      "${PORTED_DIR}/lockscreen/config.xml" "${LNF_DIR}/lockscreen/"
    if [[ -f "${STAGE_SHELL}/usr/share/yuno/shell/osd/Osd.qml" && -f "${STAGE_SHELL}/usr/share/yuno/shell/osd/OsdItem.qml" ]]; then
      cp -a "${STAGE_SHELL}/usr/share/yuno/shell/osd/Osd.qml" "${STAGE_SHELL}/usr/share/yuno/shell/osd/OsdItem.qml" "${LNF_DIR}/osd/"
    fi
  done

  # Plasma 6.3 kscreenlocker_greet loads lockscreen from shells/org.kde.plasma.desktop/contents/lockscreen/.
  SHELL_LOCK_DEST="/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen"
  LOCK_LNF_SRC="/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/lockscreen"
  LOCK_FILES=()
  for f in "${PORTED_DIR}/lockscreen/"*.qml "${PORTED_DIR}/lockscreen/"*.js "${PORTED_DIR}/lockscreen/config.xml"; do
    [[ -f "$f" ]] && LOCK_FILES+=("$(basename "$f")")
  done
  if (( ${#LOCK_FILES[@]} > 0 )); then
    mkdir -p "${STAGE_THEME}${SHELL_LOCK_DEST}"
    for f in "${LOCK_FILES[@]}"; do
      cp -a "${PORTED_DIR}/lockscreen/${f}" "${STAGE_THEME}${SHELL_LOCK_DEST}/${f}"
    done
  fi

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
  # Seed both GTK versions in new user profiles.
  for gtk_dir in gtk-3.0 gtk-4.0; do
    install -Dm644 "${PORTED_DIR}/config/${gtk_dir}/settings.ini" \
      "${STAGE_THEME}/etc/skel/.config/${gtk_dir}/settings.ini"
    install -Dm644 "${PORTED_DIR}/config/${gtk_dir}/gtk.css" \
      "${STAGE_THEME}/etc/skel/.config/${gtk_dir}/gtk.css"
    install -m644 "${PORTED_DIR}/config/gtk-3.0"/caption-*.svg "${STAGE_THEME}/etc/skel/.config/${gtk_dir}/"
    install -m644 "${PORTED_DIR}/config/gtk-3.0"/caption-*.svg "${STAGE_THEME}/etc/xdg/${gtk_dir}/"
  done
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
  if (( ${#LOCK_FILES[@]} > 0 )); then
    LOCK_LIST="${LOCK_FILES[*]}"
    cat <<EOF > "${STAGE_THEME}/DEBIAN/preinst"
#!/bin/sh
set -e
LOCK="${SHELL_LOCK_DEST}"
case "\${1:-}" in
  install|upgrade)
    for f in ${LOCK_LIST}; do
      if [ -z "\$(dpkg-divert --listpackage "\$LOCK/\$f" 2>/dev/null || true)" ]; then
        dpkg-divert --package yuno-theme --add --rename --divert "\$LOCK/\$f.plasma" "\$LOCK/\$f"
      fi
    done
    ;;
esac
exit 0
EOF
    cat <<EOF > "${STAGE_THEME}/DEBIAN/postrm"
#!/bin/sh
set -e
LOCK="${SHELL_LOCK_DEST}"
case "\${1:-}" in
  remove|purge|disappear|abort-install)
    for f in ${LOCK_LIST}; do
      if [ "\$(dpkg-divert --listpackage "\$LOCK/\$f" 2>/dev/null || true)" = "yuno-theme" ]; then
        dpkg-divert --package yuno-theme --remove --rename --divert "\$LOCK/\$f.plasma" "\$LOCK/\$f"
      fi
    done
    ;;
esac
exit 0
EOF
    chmod 0755 "${STAGE_THEME}/DEBIAN/preinst" "${STAGE_THEME}/DEBIAN/postrm"
  fi
  if [[ -d "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents" ]]; then
    cp -a "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/layouts/." \
      "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/layouts/"
    cp -a "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents/defaults" \
      "${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.day.desktop/contents/defaults"
    sed -i 's/YunoNight/YunoDay/g; s/org\.yuno\.night\.desktop/org.yuno.day.desktop/g; s/Theme=Yuno-Dark/Theme=Yuno/g' \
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

  printf '==> Building yuno-archive -> %s/yuno-archive.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_ARCHIVE}" "${OUT_DIR}/yuno-archive.deb"

  printf '==> Building yuno-files -> %s/yuno-files.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_FILES}" "${OUT_DIR}/yuno-files.deb"

  printf '==> Building yuno-settings -> %s/yuno-settings.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_SETTINGS}" "${OUT_DIR}/yuno-settings.deb"

  if [[ -d "${STAGE_TASKMGR}/DEBIAN" ]]; then
    printf '==> Building yuno-taskmanager -> %s/yuno-taskmanager.deb\n' "${OUT_DIR}"
    dpkg-deb --root-owner-group --build "${STAGE_TASKMGR}" "${OUT_DIR}/yuno-taskmanager.deb"
  fi

  if [[ -d "${STAGE_DISKMGR}/DEBIAN" ]]; then
    printf '==> Building yuno-diskmanager -> %s/yuno-diskmanager.deb\n' "${OUT_DIR}"
    dpkg-deb --root-owner-group --build "${STAGE_DISKMGR}" "${OUT_DIR}/yuno-diskmanager.deb"
  fi

  printf '==> Building yuno-theme -> %s/yuno-theme.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_THEME}" "${OUT_DIR}/yuno-theme.deb"

  printf '==> Building plymouth-theme-yuno -> %s/plymouth-theme-yuno.deb\n' "${OUT_DIR}"
  dpkg-deb --root-owner-group --build "${STAGE_PLYMOUTH}" "${OUT_DIR}/plymouth-theme-yuno.deb"

  printf '==> Built desktop packages in %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
fi
