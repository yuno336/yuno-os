#!/usr/bin/env sh
# Ensure first-time Plasma sessions default to Yuno Night (Raye) look-and-feel.
if [ -z "${HOME:-}" ]; then
  return 0 2>/dev/null || exit 0
fi

STAMP="${XDG_STATE_HOME:-$HOME/.local/state}/yuno/lookandfeel-applied"
if [ ! -f "${STAMP}" ] && command -v plasma-apply-lookandfeel >/dev/null 2>&1; then
  mkdir -p "$(dirname "${STAMP}")"
  if plasma-apply-lookandfeel -a org.yuno.night.desktop >/dev/null 2>&1; then
    touch "${STAMP}"
  fi
fi
