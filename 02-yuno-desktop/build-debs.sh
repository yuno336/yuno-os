#!/usr/bin/env bash
# Build yuno-tuning, yuno-plasma-ui, yuno-theme, and plymouth-theme-yuno .debs into dist/.
# Adapts pure-QML UI, SDDM, Lockscreen, KWin effects/TabBox/Outline, icons, cursors, sounds,
# colors, and fonts from upstream visual sources, rebranding everything cleanly to Yuno OS
# and layering custom Yuno 4K wallpapers + Windows-to-YUNO Plymouth morph animations.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist"
WORK_DIR="${SCRIPT_DIR}/work"
UPSTREAM_REPO_URL="${UPSTREAM_REPO_URL:-https://github.com/Raye-Linux/theme.git}"
UPSTREAM_COMMIT="${UPSTREAM_COMMIT:-18a7a9820d635df6eff5ee88123afcc9a1e17e8e}"
UPSTREAM_DIR="${WORK_DIR}/upstream-theme"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Build all Yuno OS desktop & theme Debian packages into dist/.

Options:
  --out <dir>       Output directory for .deb files (default: ${OUT_DIR})
  --upstream-dir <dir> Pre-cloned upstream visual asset checkout (optional)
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
  for tool in dpkg-deb git python3; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
      printf 'Error: required tool not found: %s\n' "${tool}" >&2
      exit 1
    fi
  done
fi

run_cmd mkdir -p "${OUT_DIR}" "${WORK_DIR}"

# 1. Fetch pinned upstream UI visual assets into temporary work dir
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

# 2. Stage & cleanly rebrand all pure-QML UI modules, themes, SDDM, Lockscreen, KWin & fonts
STAGE_THEME="${WORK_DIR}/stage-yuno-theme"
STAGE_PLYMOUTH="${WORK_DIR}/stage-plymouth-theme-yuno"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  rm -rf "${STAGE_THEME}" "${STAGE_PLYMOUTH}"
  DEB_MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo 'x86_64-linux-gnu')"
  QT6_QML_ROOT="${STAGE_THEME}/usr/lib/${DEB_MULTIARCH}/qt6/qml"

  mkdir -p \
    "${STAGE_THEME}/usr/share/color-schemes" \
    "${STAGE_THEME}/usr/share/plasma/desktoptheme" \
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
    "${STAGE_THEME}/usr/share/kwin/effects" \
    "${STAGE_THEME}/usr/share/kwin/scripts/yuno_openmaximized" \
    "${STAGE_THEME}/usr/share/kwin/tabbox/yuno" \
    "${STAGE_THEME}/usr/share/yuno/kwin" \
    "${STAGE_THEME}/usr/share/yuno/signin/icons" \
    "${STAGE_THEME}/usr/share/sddm/themes/yuno" \
    "${STAGE_THEME}/boot/grub/themes/yuno/icons" \
    "${STAGE_THEME}/etc/fonts/conf.d" \
    "${STAGE_THEME}/etc/xdg" \
    "${QT6_QML_ROOT}/org/yuno/ui" \
    "${QT6_QML_ROOT}/org/yuno/signin"

  # Colors & Syntax Highlighting
  cp -a "${UPSTREAM_DIR}/colors/RayeNight.colors" "${STAGE_THEME}/usr/share/color-schemes/YunoNight.colors"
  cp -a "${UPSTREAM_DIR}/colors/RayeDay.colors" "${STAGE_THEME}/usr/share/color-schemes/YunoDay.colors"
  cp -a "${UPSTREAM_DIR}/colors/editor/RayeNight.theme" "${STAGE_THEME}/usr/share/org.kde.syntax-highlighting/themes/YunoNight.theme"
  cp -a "${UPSTREAM_DIR}/colors/editor/RayeDay.theme" "${STAGE_THEME}/usr/share/org.kde.syntax-highlighting/themes/YunoDay.theme"

  # Plasma Desktop Theme
  cp -a "${UPSTREAM_DIR}/desktoptheme/raye/." "${STAGE_THEME}/usr/share/plasma/desktoptheme/yuno/"

  # Icons & Cursors (merged cleanly as Yuno & Yuno-Dark)
  cp -a "${UPSTREAM_DIR}/icons/Raye/." "${STAGE_THEME}/usr/share/icons/Yuno/"
  cp -a "${UPSTREAM_DIR}/icons/Raye-Dark/." "${STAGE_THEME}/usr/share/icons/Yuno-Dark/"
  cp -a "${UPSTREAM_DIR}/cursors/Raye/cursors" "${STAGE_THEME}/usr/share/icons/Yuno/"
  if [[ -f "${UPSTREAM_DIR}/cursors/Raye/cursor.theme" ]]; then
    cp -a "${UPSTREAM_DIR}/cursors/Raye/cursor.theme" "${STAGE_THEME}/usr/share/icons/Yuno/cursor.theme"
  fi
  if [[ -d "${UPSTREAM_DIR}/cursors/Raye-Dark/cursors" ]]; then
    cp -a "${UPSTREAM_DIR}/cursors/Raye-Dark/cursors" "${STAGE_THEME}/usr/share/icons/Yuno-Dark/"
  fi

  # Sounds
  cp -a "${UPSTREAM_DIR}/sounds/raye/." "${STAGE_THEME}/usr/share/sounds/yuno/"

  # Fallback Secondary Wallpapers (Primary wallpaper is Yuno Night generated below)
  cp -a "${UPSTREAM_DIR}/wallpaper/Raye-Strata/." "${STAGE_THEME}/usr/share/wallpapers/Yuno-Strata/"
  cp -a "${UPSTREAM_DIR}/wallpaper/Raye-Lumen/." "${STAGE_THEME}/usr/share/wallpapers/Yuno-Lumen/"

  # Konsole
  cp -a "${UPSTREAM_DIR}/konsole/konsolerc" "${STAGE_THEME}/etc/xdg/konsolerc"
  cp -a "${UPSTREAM_DIR}/konsole/Raye.profile" "${STAGE_THEME}/usr/share/konsole/Yuno.profile"
  cp -a "${UPSTREAM_DIR}/konsole/RayeNight.colorscheme" "${STAGE_THEME}/usr/share/konsole/YunoNight.colorscheme"
  cp -a "${UPSTREAM_DIR}/konsole/RayeDay.colorscheme" "${STAGE_THEME}/usr/share/konsole/YunoDay.colorscheme"

  # Pure-QML Shared UI Module (org.yuno.ui) & Sign-In Module (org.yuno.signin)
  cp -a "${UPSTREAM_DIR}/qml/org/raye/ui/qmldir" "${QT6_QML_ROOT}/org/yuno/ui/"
  for qml_file in "${UPSTREAM_DIR}/qml/org/raye/ui/"*.qml; do
    base_qml="$(basename "${qml_file}")"
    [[ "${base_qml}" == "MicaWindow.qml" ]] && continue
    cp -a "${qml_file}" "${QT6_QML_ROOT}/org/yuno/ui/${base_qml}"
  done
  sed -i '/MicaWindow/d' "${QT6_QML_ROOT}/org/yuno/ui/qmldir"

  cp -a "${UPSTREAM_DIR}/signin/org/raye/signin/qmldir" "${QT6_QML_ROOT}/org/yuno/signin/"
  cp -a "${UPSTREAM_DIR}/signin/org/raye/signin/"*.qml "${QT6_QML_ROOT}/org/yuno/signin/"
  cp -a "${UPSTREAM_DIR}/assets/signin/icons/"*.svg "${STAGE_THEME}/usr/share/yuno/signin/icons/"

  # Pure-QML SDDM Theme (yuno)
  cp -a "${UPSTREAM_DIR}/sddm/raye/"*.qml "${UPSTREAM_DIR}/sddm/raye/"*.js \
    "${UPSTREAM_DIR}/sddm/raye/theme.conf" "${UPSTREAM_DIR}/sddm/raye/metadata.desktop" \
    "${STAGE_THEME}/usr/share/sddm/themes/yuno/"

  # Pure-QML Lockscreen & Logout (mounted inside org.yuno.night.desktop LookAndFeel)
  LNF_NIGHT="${STAGE_THEME}/usr/share/plasma/look-and-feel/org.yuno.night.desktop/contents"
  mkdir -p "${LNF_NIGHT}/lockscreen" "${LNF_NIGHT}/logout"
  cp -a "${UPSTREAM_DIR}/lockscreen/"*.qml "${UPSTREAM_DIR}/lockscreen/"*.js \
    "${UPSTREAM_DIR}/lockscreen/config.xml" "${LNF_NIGHT}/lockscreen/"
  cp -a "${UPSTREAM_DIR}/lookandfeel/org.raye.night.desktop/contents/logout/." "${LNF_NIGHT}/logout/"

  # KWin JS Effects, OpenMaximized script, Outline QML & Alt+Tab Switcher (Wayland + X11 paths)
  for kwin_root in "${STAGE_THEME}/usr/share/kwin-wayland" "${STAGE_THEME}/usr/share/kwin"; do
    cp -a "${UPSTREAM_DIR}/kwin/effects/raye_windows" "${kwin_root}/effects/yuno_windows"
    cp -a "${UPSTREAM_DIR}/kwin/effects/raye_popups" "${kwin_root}/effects/yuno_popups"
    cp -a "${UPSTREAM_DIR}/kwin/effects/raye_maximize" "${kwin_root}/effects/yuno_maximize"
    cp -a "${UPSTREAM_DIR}/shell/openmaximized/kwin/." "${kwin_root}/scripts/yuno_openmaximized/"
    cp -a "${UPSTREAM_DIR}/shell/tabbox/raye/package/." "${kwin_root}/tabbox/yuno/"
  done
  cp -a "${UPSTREAM_DIR}/shell/kwin/org.raye.snap/package/contents/ui/Outline.qml" \
    "${UPSTREAM_DIR}/shell/kwin/org.raye.snap/package/contents/ui/Landing.qml" \
    "${STAGE_THEME}/usr/share/yuno/kwin/"

  # GRUB binary widgets & GTK/Fontconfig defaults
  cp -a "${UPSTREAM_DIR}/grub/raye/"*.png "${STAGE_THEME}/boot/grub/themes/yuno/"
  cp -a "${UPSTREAM_DIR}/grub/raye/icons/"* "${STAGE_THEME}/boot/grub/themes/yuno/icons/"
  cp -a "${UPSTREAM_DIR}/config/gtk-3.0" "${UPSTREAM_DIR}/config/gtk-4.0" \
    "${UPSTREAM_DIR}/config/kwinrulesrc" "${UPSTREAM_DIR}/config/plasmaparc" "${STAGE_THEME}/etc/xdg/"
  cp -a "${UPSTREAM_DIR}/config/fonts/50-raye-fonts.conf" "${STAGE_THEME}/etc/fonts/conf.d/50-yuno-fonts.conf"

  # Rebrand all staged upstream files cleanly to Yuno OS (remove Raye branding & broken C++ probes)
  python3 - "${STAGE_THEME}" <<'PYEOF'
import os, sys

root = sys.argv[1]
replacements = [
    ("org.raye.ui.effects", "org.yuno.ui.disabled"),
    ("org.raye.signin", "org.yuno.signin"),
    ("org.raye.ui", "org.yuno.ui"),
    ("org.raye.night.desktop", "org.yuno.night.desktop"),
    ("org.raye.day.desktop", "org.yuno.day.desktop"),
    ("org.raye.openmaximized", "yuno_openmaximized"),
    ("org.raye.snap", "yuno_snap"),
    ("RayePalette", "YunoPalette"),
    ("raye_windows", "yuno_windows"),
    ("raye_popups", "yuno_popups"),
    ("raye_maximize", "yuno_maximize"),
    ("RayeNight", "YunoNight"),
    ("RayeDay", "YunoDay"),
    ("Raye Night", "Yuno Night"),
    ("Raye Day", "Yuno Day"),
    ("Raye Dark", "Yuno Dark"),
    ("Raye-Dark", "Yuno-Dark"),
    ("Raye-Strata", "Yuno-Strata"),
    ("Raye-Lumen", "Yuno-Lumen"),
    ("Raye Strata", "Yuno Strata"),
    ("Raye Lumen", "Yuno Lumen"),
    ("Raye Linux", "Yuno OS"),
    ("techoraye", "Yuno OS"),
    ("/usr/share/raye/signin/", "/usr/share/yuno/signin/"),
    ("/usr/share/wallpapers/Raye/", "/usr/share/wallpapers/Yuno/"),
    ("/usr/share/pixmaps/raye-eye.png", "/usr/share/pixmaps/yuno-logo.png"),
    ("raye-night-blur-", "yuno-night-blur-"),
    ("raye.profile", "Yuno.profile"),
    ("Raye.profile", "Yuno.profile"),
    ('i18nd("raye_shell_tabbox",', 'i18n('),
    ("raye", "yuno"),
    ("Raye", "Yuno"),
]

text_exts = (".qml", ".js", ".json", ".colors", ".theme", ".colorscheme", ".profile", ".desktop", ".xml", ".conf", ".ini", "")
text_names = {"qmldir", "metadata.desktop", "metadata.json", "index.theme", "theme.conf", "konsolerc", "kwinrulesrc", "plasmaparc", "settings.ini"}

for dirpath, _, filenames in os.walk(root):
    for fn in filenames:
        if not (fn in text_names or fn.endswith((".qml", ".js", ".json", ".colors", ".theme", ".colorscheme", ".profile", ".desktop", ".xml", ".conf", ".ini", ".service", ".sh"))):
            continue
        p = os.path.join(dirpath, fn)
        try:
            with open(p, "r", encoding="utf-8") as fp:
                data = fp.read()
        except UnicodeDecodeError:
            continue
        orig = data
        for old, new in replacements:
            data = data.replace(old, new)
        # Ensure Plasma desktoptheme uses Yuno name cleanly without Raye inheritance conflicts
        if fn == "index.theme" and "/icons/Yuno-Dark/" in p.replace("\\", "/"):
            data = data.replace("Inherits=breeze-dark,Papirus-Dark,hicolor", "Inherits=Yuno,breeze-dark,Papirus-Dark,hicolor")
        if data != orig:
            with open(p, "w", encoding="utf-8", newline="\n") as fp:
                fp.write(data)
PYEOF

  # Write primary Yuno wallpaper metadata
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

  # Overlay Yuno-specific configs, LookAndFeel, SDDM conf, and Plymouth scripts
  cp -a "${SCRIPT_DIR}/yuno-theme/." "${STAGE_THEME}/"
  cp -a "${SCRIPT_DIR}/plymouth-theme-yuno/." "${STAGE_PLYMOUTH}/"
fi

printf '==> Generating Yuno icons, custom 4K wallpapers, SDDM/Lockscreen backdrops & Plymouth morph sprites\n'
run_cmd python3 "${REPO_ROOT}/scripts/generate-yuno-assets.py" \
  --theme-out "${STAGE_THEME}" \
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

# 4. Build yuno-theme & plymouth-theme-yuno from staged work dirs
if [[ "${DRY_RUN}" -eq 0 ]]; then
  chmod 0755 "${STAGE_THEME}/DEBIAN/postinst"
  chmod 0755 "${STAGE_THEME}/etc/xdg/plasma-workspace/env/10-yuno-lookandfeel.sh"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/postinst"
  chmod 0755 "${STAGE_PLYMOUTH}/DEBIAN/prerm"
fi
printf '==> Building yuno-theme -> %s/yuno-theme.deb\n' "${OUT_DIR}"
run_cmd dpkg-deb --root-owner-group --build "${STAGE_THEME}" "${OUT_DIR}/yuno-theme.deb"

printf '==> Building plymouth-theme-yuno -> %s/plymouth-theme-yuno.deb\n' "${OUT_DIR}"
run_cmd dpkg-deb --root-owner-group --build "${STAGE_PLYMOUTH}" "${OUT_DIR}/plymouth-theme-yuno.deb"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  printf '==> Built desktop packages in %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
fi
