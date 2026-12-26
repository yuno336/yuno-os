#!/usr/bin/env bash
# Build Yuno OS live-hybrid ISO inside a privileged Debian 13 (Trixie) container
# with /dev/loop0 and /dev/loop-control mounted (AGENTS.md).
# Outputs ISO to dist/ (gitignored). Never commit .iso binaries.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist"
PKGS_CHROOT_DIR="${SCRIPT_DIR}/config/packages.chroot"
DKMS_SRC="${REPO_ROOT}/01-yuno-kernel/dkms/99-yuno-clang.conf"
DKMS_DEST_DIR="${SCRIPT_DIR}/config/includes.chroot/etc/dkms/framework.conf.d"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Run live-build (lb clean, lb config, lb build) to generate Yuno OS Live ISO.

Options:
  --out <dir>     Output directory for ISO artifacts (default: ${OUT_DIR})
  --dry-run       Print actions without running live-build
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

if [[ "${DRY_RUN}" -eq 0 ]]; then
  if [[ "${EUID}" -ne 0 ]]; then
    printf 'Error: build-iso.sh must run as root inside the privileged Debian Trixie container.\n' >&2
    exit 1
  fi
  for dev in /dev/loop0 /dev/loop-control; do
    if [[ ! -e "${dev}" ]]; then
      printf 'Error: required loop device missing: %s\n' "${dev}" >&2
      printf 'Hint: pass --privileged --device /dev/loop0 --device /dev/loop-control to docker run.\n' >&2
      exit 1
    fi
  done
  if ! command -v lb >/dev/null 2>&1; then
    printf 'Error: live-build (lb) not found. Install with: apt-get install -y --no-install-recommends live-build\n' >&2
    exit 1
  fi
fi

printf '==> Staging Yuno OS local packages and DKMS Clang config...\n'
run_cmd mkdir -p "${PKGS_CHROOT_DIR}" "${DKMS_DEST_DIR}" "${OUT_DIR}"

if [[ -f "${DKMS_SRC}" ]]; then
  run_cmd cp "${DKMS_SRC}" "${DKMS_DEST_DIR}/99-yuno-clang.conf"
fi

for dist_dir in "${REPO_ROOT}/01-yuno-kernel/dist" "${REPO_ROOT}/02-yuno-desktop/dist"; do
  if [[ -d "${dist_dir}" ]]; then
    shopt -s nullglob
    debs=("${dist_dir}"/*.deb)
    shopt -u nullglob
    for deb in "${debs[@]}"; do
      deb_base="$(basename "${deb}")"
      if [[ "${deb_base}" == *-dbg_*.deb || "${deb_base}" == *-dbg.deb || "${deb_base}" == linux-libc-dev_*.deb ]]; then
        printf '==> Skipping non-ISO package for Live ISO: %s\n' "${deb_base}"
        continue
      fi
      if [[ "${DRY_RUN}" -eq 1 ]]; then
        printf '[dry-run] stage %s -> %s/\n' "${deb}" "${PKGS_CHROOT_DIR}"
      else
        pkg_name="$(dpkg-deb -f "${deb}" Package)"
        pkg_ver="$(dpkg-deb -f "${deb}" Version)"
        pkg_arch="$(dpkg-deb -f "${deb}" Architecture)"
        cp -- "${deb}" "${PKGS_CHROOT_DIR}/${pkg_name}_${pkg_ver}_${pkg_arch}.deb"
      fi
    done
  fi
done

if [[ "${DRY_RUN}" -eq 0 ]]; then
  shopt -s nullglob
  kernel_debs=("${PKGS_CHROOT_DIR}"/linux-image-*.deb)
  shopt -u nullglob
  if [[ ${#kernel_debs[@]} -ne 1 ]]; then
    printf 'Error: expected exactly 1 linux-image-*.deb in %s, found %d\n' "${PKGS_CHROOT_DIR}" "${#kernel_debs[@]}" >&2
    exit 1
  fi
  kpkg_name="$(dpkg-deb -f "${kernel_debs[0]}" Package)"
  export YUNO_LINUX_FLAVOUR="${kpkg_name#linux-image-}"
  printf '==> Using custom kernel flavour: %s (%s)\n' "${YUNO_LINUX_FLAVOUR}" "${kpkg_name}"
fi

run_cmd chmod 0755 "${SCRIPT_DIR}/auto/config"
for hook in "${SCRIPT_DIR}/config/hooks/live/"*.hook.chroot; do
  [[ -e "${hook}" ]] && run_cmd chmod 0755 "${hook}"
done

printf '==> Running live-build in %s\n' "${SCRIPT_DIR}"
if [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] (cd %s && lb clean && lb config && lb build)\n' "${SCRIPT_DIR}"
  printf '[dry-run] mv %s/live-image-amd64.hybrid.iso %s/yuno-os-amd64.iso\n' "${SCRIPT_DIR}" "${OUT_DIR}"
else
  (
    cd "${SCRIPT_DIR}"
    lb clean
    lb config
    lb build
  )
  iso_src="${SCRIPT_DIR}/live-image-amd64.hybrid.iso"
  if [[ ! -f "${iso_src}" ]]; then
    printf 'Error: expected ISO not found: %s\n' "${iso_src}" >&2
    exit 1
  fi
  iso_dst="${OUT_DIR}/yuno-os-$(date -u +%Y%m%d)-amd64.iso"
  mv -- "${iso_src}" "${iso_dst}"
  (
    cd "${OUT_DIR}"
    iso_base="$(basename "${iso_dst}")"
    sha256sum "${iso_base}" > "${iso_base}.sha256"
  )
  printf '==> ISO built: %s\n' "${iso_dst}"
  printf '==> Upload to GitHub Releases via: gh release upload <tag> %s %s.sha256\n' "${iso_dst}" "${iso_dst}"
fi
