#!/usr/bin/env bash
# Build yuno-tuning, yuno-plasma-ui, and yuno-wincompat .deb packages into dist/ (gitignored).
# Guardrail (AGENTS.md): Never commit .deb binaries to git.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Build yuno-tuning, yuno-plasma-ui, and yuno-wincompat Debian packages using dpkg-deb.

Options:
  --out <dir>     Output directory (default: ${OUT_DIR})
  --dry-run       Print actions without building .deb files
  -h, --help      Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out)
      OUT_DIR="${2:?Missing value for --out}"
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

if [[ "${DRY_RUN}" -eq 0 ]] && ! command -v dpkg-deb >/dev/null 2>&1; then
  printf 'Error: dpkg-deb not found.\n' >&2
  exit 1
fi

run_cmd mkdir -p "${OUT_DIR}"

for pkg in yuno-tuning yuno-plasma-ui yuno-wincompat; do
  pkg_dir="${SCRIPT_DIR}/${pkg}"
  [[ -d "${pkg_dir}" ]] || continue
  if [[ ! -f "${pkg_dir}/DEBIAN/control" ]]; then
    printf 'Error: missing control file: %s/DEBIAN/control\n' "${pkg_dir}" >&2
    exit 1
  fi

  pkg_ver="$(awk -F': ' '/^Version:/ {print $2}' "${pkg_dir}/DEBIAN/control" | tr -d '[:space:]')"
  pkg_arch="$(awk -F': ' '/^Architecture:/ {print $2}' "${pkg_dir}/DEBIAN/control" | tr -d '[:space:]')"
  out_deb="${OUT_DIR}/${pkg}_${pkg_ver}_${pkg_arch}.deb"

  printf '==> Building %s -> %s\n' "${pkg}" "${out_deb}"
  for script in \
    "${pkg_dir}/DEBIAN/postinst" \
    "${pkg_dir}/DEBIAN/prerm" \
    "${pkg_dir}/usr/bin/"* \
    "${pkg_dir}/usr/libexec/"*; do
    if [[ -f "${script}" ]]; then
      run_cmd chmod 0755 "${script}"
    fi
  done
  run_cmd dpkg-deb --root-owner-group --build "${pkg_dir}" "${out_deb}"
done

if [[ "${DRY_RUN}" -eq 0 ]]; then
  printf '==> Built desktop packages in %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
  printf '==> Upload to GitHub Releases via: gh release upload <tag> %s/*.deb\n' "${OUT_DIR}"
fi
