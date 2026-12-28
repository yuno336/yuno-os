#!/usr/bin/env sh
# Ensure first-time Plasma sessions default to Yuno Night look-and-feel.
if [ -z "${HOME:-}" ]; then
  return 0 2>/dev/null || exit 0
fi

# kdeglobals already selects Yuno Night. Starting a Qt GUI here activates
# the KDE portal before the Wayland display is available to systemd.
# Corona uses SimpleConfig and loads actions before running the layout.
# Migrate stock bindings once, preserving user-selected plugins.
(
  rc=plasma-org.kde.plasma.desktop-appletsrc
  stamp="${XDG_STATE_HOME:-$HOME/.local/state}/yuno/desktop-actions-v1"
  [ ! -e "$stamp" ] || exit 0
  command -v kreadconfig6 >/dev/null && command -v kwriteconfig6 >/dev/null || exit 0
  for kind in 0 1; do
    set -- --file "$rc" --group ActionPlugins --group "$kind" --key 'RightButton;NoModifier'
    current=$(kreadconfig6 "$@")
    case "$current" in
      ''|org.kde.contextmenu)
        kwriteconfig6 "$@" org.yuno.desktopmenu || exit 0 ;;
    esac
  done
  mkdir -p "$(dirname "$stamp")" && touch "$stamp"
)
