#!/usr/bin/env bash
# Build Yuno OS Debian kernel packages (.deb) using Clang/LLD (bindeb-pkg).
# Outputs artifacts to dist/ (gitignored). Never commit .deb binaries.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="${SCRIPT_DIR}/work/linux-src"
OUT_DIR="${SCRIPT_DIR}/dist"
LOCALVERSION="${LOCALVERSION:--yuno}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 2)}"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Compile configured linux-cachyos kernel with Clang/LLD and build .deb packages.

Options:
  --src <dir>             Kernel source directory (default: ${SRC_DIR})
  --out <dir>             Output directory for .deb artifacts (default: ${OUT_DIR})
  --localversion <str>    Kernel LOCALVERSION suffix (default: ${LOCALVERSION})
  --jobs <n>              Parallel make jobs (default: ${JOBS})
  --dry-run               Print actions without compiling
  -h, --help              Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --src)
      SRC_DIR="${2:?Missing value for --src}"
      shift 2
      ;;
    --out)
      OUT_DIR="${2:?Missing value for --out}"
      shift 2
      ;;
    --localversion)
      LOCALVERSION="${2:?Missing value for --localversion}"
      shift 2
      ;;
    --jobs)
      JOBS="${2:?Missing value for --jobs}"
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
  for tool in clang ld.lld make dpkg-deb; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
      printf 'Error: required build tool not found: %s\n' "${tool}" >&2
      exit 1
    fi
  done
  if [[ ! -f "${SRC_DIR}/.config" ]]; then
    printf 'Error: %s/.config not found. Run configure-kernel.sh first.\n' "${SRC_DIR}" >&2
    exit 1
  fi
fi

BUILD_PARENT="$(dirname -- "${SRC_DIR}")"

printf '==> Building Yuno OS kernel .deb packages with Clang/LLD (-j%s)\n' "${JOBS}"
printf '==> Note: On 8 GB RAM hosts, ensure ThinLTO is selected and swap/zram is active.\n'

run_cmd mkdir -p "${OUT_DIR}"
run_cmd make -C "${SRC_DIR}" \
  -j"${JOBS}" \
  LLVM=1 \
  LLVM_IAS=1 \
  LOCALVERSION="${LOCALVERSION}" \
  KDEB_PKGVERSION="$(date -u +%Y%m%d%H%M)-1" \
  KDEB_COMPRESS=zstd \
  bindeb-pkg

if [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] mv %s/linux-*.deb %s/\n' "${BUILD_PARENT}" "${OUT_DIR}"
else
  shopt -s nullglob
  debs=("${BUILD_PARENT}"/linux-image-*.deb "${BUILD_PARENT}"/linux-headers-*.deb "${BUILD_PARENT}"/linux-libc-dev_*.deb)
  if [[ ${#debs[@]} -eq 0 ]]; then
    printf 'Error: no generated .deb files found in %s\n' "${BUILD_PARENT}" >&2
    exit 1
  fi
  mv -- "${debs[@]}" "${OUT_DIR}/"
  printf '==> Built packages saved to %s:\n' "${OUT_DIR}"
  ls -lh "${OUT_DIR}"/*.deb
  printf '==> Upload to GitHub Releases via: gh release upload <tag> %s/*.deb\n' "${OUT_DIR}"
fi
