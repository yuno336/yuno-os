#!/usr/bin/env bash
# Fetch linux-cachyos kernel source and patches ONLY.
# Guardrail (AGENTS.md): NEVER merge XanMod patches into CachyOS kernel.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_WORK_DIR="${SCRIPT_DIR}/work"
CACHYOS_REPO_URL="${CACHYOS_REPO_URL:-https://github.com/CachyOS/linux-cachyos.git}"
CACHYOS_REF="${CACHYOS_REF:-master}"
KERNEL_TARBALL_BASE="${KERNEL_TARBALL_BASE:-https://cdn.kernel.org/pub/linux/kernel}"

WORK_DIR="${DEFAULT_WORK_DIR}"
KERNEL_VERSION="${KERNEL_VERSION:-}"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Fetch linux-cachyos packaging/patches (no XanMod) and optional mainline tarball.

Options:
  --ref <git-ref>       CachyOS linux-cachyos branch or tag (default: ${CACHYOS_REF})
  --version <kver>      Kernel version tarball to download (e.g. 6.12.10)
  --out <dir>           Output work directory (default: ${DEFAULT_WORK_DIR})
  --dry-run             Print actions without downloading
  -h, --help            Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref)
      CACHYOS_REF="${2:?Missing value for --ref}"
      shift 2
      ;;
    --version)
      KERNEL_VERSION="${2:?Missing value for --version}"
      shift 2
      ;;
    --out)
      WORK_DIR="${2:?Missing value for --out}"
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

require_cmd() {
  if [[ "${DRY_RUN}" -eq 0 ]] && ! command -v "$1" >/dev/null 2>&1; then
    printf 'Error: required command not found: %s\n' "$1" >&2
    exit 1
  fi
}

require_cmd git
require_cmd curl
require_cmd tar

CACHYOS_DIR="${WORK_DIR}/linux-cachyos-meta"
SRC_DIR="${WORK_DIR}/linux-src"

printf '==> Fetching linux-cachyos source/patches (ref: %s)\n' "${CACHYOS_REF}"
printf '==> Guardrail check: XanMod sources are intentionally excluded.\n'

run_cmd mkdir -p "${WORK_DIR}"

if [[ -d "${CACHYOS_DIR}/.git" ]]; then
  run_cmd git -C "${CACHYOS_DIR}" fetch --depth=1 origin "${CACHYOS_REF}"
  run_cmd git -C "${CACHYOS_DIR}" checkout FETCH_HEAD
else
  run_cmd git clone --depth=1 --branch "${CACHYOS_REF}" "${CACHYOS_REPO_URL}" "${CACHYOS_DIR}"
fi

if [[ -n "${KERNEL_VERSION}" ]]; then
  major="${KERNEL_VERSION%%.*}"
  tarball="linux-${KERNEL_VERSION}.tar.xz"
  tarball_url="${KERNEL_TARBALL_BASE}/v${major}.x/${tarball}"
  sha_url="${KERNEL_TARBALL_BASE}/v${major}.x/sha256sums.asc"
  tarball_path="${WORK_DIR}/${tarball}"
  sha_path="${WORK_DIR}/sha256sums.asc"

  printf '==> Fetching kernel tarball: %s\n' "${tarball_url}"
  run_cmd curl -fsSL "${tarball_url}" -o "${tarball_path}"
  run_cmd curl -fsSL "${sha_url}" -o "${sha_path}"

  if [[ "${DRY_RUN}" -eq 0 ]]; then
    expected_sha="$(grep -E "[[:space:]]${tarball}\$" "${sha_path}" | head -n 1 || true)"
    if [[ -z "${expected_sha}" ]]; then
      printf 'Error: could not find SHA-256 entry for %s in sha256sums.asc\n' "${tarball}" >&2
      exit 1
    fi
    (
      cd "${WORK_DIR}"
      printf '%s\n' "${expected_sha}" | sha256sum -c -
    )
  else
    printf '[dry-run] sha256sum -c entry for %s from %s\n' "${tarball}" "${sha_path}"
  fi

  run_cmd rm -rf "${SRC_DIR}"
  run_cmd mkdir -p "${SRC_DIR}"
  run_cmd tar -xf "${tarball_path}" --strip-components=1 -C "${SRC_DIR}"
  printf '==> Ready: %s\n' "${SRC_DIR}"
  printf '==> Apply ONLY linux-cachyos patches from %s before configure-kernel.sh.\n' "${CACHYOS_DIR}"
else
  printf '==> Note: --version not specified; fetched CachyOS metadata/patches only into %s.\n' "${CACHYOS_DIR}"
fi
