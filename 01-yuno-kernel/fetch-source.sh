#!/usr/bin/env bash
# Fetch linux-cachyos kernel source, base config, and CachyOS patches ONLY.
# Guardrail (AGENTS.md): NEVER merge XanMod patches into CachyOS kernel.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_WORK_DIR="${SCRIPT_DIR}/work"
CACHYOS_REPO_URL="${CACHYOS_REPO_URL:-https://github.com/CachyOS/linux-cachyos.git}"
CACHYOS_PATCHES_URL="${CACHYOS_PATCHES_URL:-https://github.com/CachyOS/kernel-patches.git}"
CACHYOS_REF="${CACHYOS_REF:-master}"
CACHYOS_FLAVOR="${CACHYOS_FLAVOR:-linux-cachyos-lts}"
KERNEL_TARBALL_BASE="${KERNEL_TARBALL_BASE:-https://cdn.kernel.org/pub/linux/kernel}"

WORK_DIR="${DEFAULT_WORK_DIR}"
KERNEL_VERSION="${KERNEL_VERSION:-}"
CPUSCHED="${CPUSCHED:-bore}"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Fetch linux-cachyos source/patches (no XanMod) and extract ready-to-configure linux-src.
By default, reads .SRCINFO from linux-cachyos-lts (or --flavor) to download the
official pre-patched CachyOS release tarball and applies BORE + dkms-clang patches.

Options:
  --ref <git-ref>       CachyOS repo branch/tag (default: ${CACHYOS_REF})
  --flavor <name>       linux-cachyos-lts or linux-cachyos (default: ${CACHYOS_FLAVOR})
  --sched <name>        bore or eevdf (default: ${CPUSCHED})
  --version <kver>      Optional mainline kernel.org version override (e.g. 6.18.69)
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
    --flavor)
      CACHYOS_FLAVOR="${2:?Missing value for --flavor}"
      shift 2
      ;;
    --sched)
      CPUSCHED="${2:?Missing value for --sched}"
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
require_cmd patch

CACHYOS_DIR="${WORK_DIR}/linux-cachyos-meta"
PATCHES_DIR="${WORK_DIR}/cachyos-kernel-patches"
SRC_DIR="${WORK_DIR}/linux-src"

printf '==> Fetching linux-cachyos metadata & kernel-patches (ref: %s, flavor: %s)\n' "${CACHYOS_REF}" "${CACHYOS_FLAVOR}"
printf '==> Guardrail check: XanMod sources are intentionally excluded.\n'

run_cmd mkdir -p "${WORK_DIR}"

clone_or_update() {
  local url="$1"
  local dest="$2"
  local ref="$3"
  if [[ -d "${dest}/.git" ]]; then
    run_cmd git -C "${dest}" fetch --depth=1 origin "${ref}"
    run_cmd git -C "${dest}" checkout -f FETCH_HEAD
  else
    run_cmd git clone --depth=1 --branch "${ref}" "${url}" "${dest}"
  fi
}

clone_or_update "${CACHYOS_REPO_URL}" "${CACHYOS_DIR}" "${CACHYOS_REF}"
clone_or_update "${CACHYOS_PATCHES_URL}" "${PATCHES_DIR}" "master"

FLAVOR_DIR="${CACHYOS_DIR}/${CACHYOS_FLAVOR}"
if [[ "${DRY_RUN}" -eq 0 && ! -f "${FLAVOR_DIR}/.SRCINFO" ]]; then
  printf 'Error: missing .SRCINFO in %s\n' "${FLAVOR_DIR}" >&2
  exit 1
fi

if [[ "${DRY_RUN}" -eq 0 && -f "${FLAVOR_DIR}/config" ]]; then
  cp "${FLAVOR_DIR}/config" "${WORK_DIR}/cachyos-base.config"
  printf '==> Saved CachyOS base config -> %s/cachyos-base.config\n' "${WORK_DIR}"
fi

apply_patch_required() {
  local p="$1"
  if [[ ! -f "${p}" ]]; then
    printf 'Error: required CachyOS patch missing: %s\n' "${p}" >&2
    exit 1
  fi
  printf '==> Applying CachyOS patch: %s\n' "$(basename "${p}")"
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] patch -d %s -Np1 < %s\n' "${SRC_DIR}" "${p}"
  else
    patch -d "${SRC_DIR}" -Np1 --forward < "${p}"
  fi
}

apply_patch_if_exists() {
  local p="$1"
  if [[ -f "${p}" ]]; then
    apply_patch_required "${p}"
  fi
}

if [[ -n "${KERNEL_VERSION}" ]]; then
  major="${KERNEL_VERSION%%.*}"
  major_minor="${KERNEL_VERSION%.*}"
  tarball="linux-${KERNEL_VERSION}.tar.xz"
  tarball_url="${KERNEL_TARBALL_BASE}/v${major}.x/${tarball}"
  sha_url="${KERNEL_TARBALL_BASE}/v${major}.x/sha256sums.asc"
  tarball_path="${WORK_DIR}/${tarball}"
  sha_path="${WORK_DIR}/sha256sums.asc"

  printf '==> Fetching mainline tarball: %s\n' "${tarball_url}"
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
  fi

  run_cmd rm -rf "${SRC_DIR}"
  run_cmd mkdir -p "${SRC_DIR}"
  run_cmd tar -xf "${tarball_path}" --strip-components=1 -C "${SRC_DIR}"
  run_cmd rm -f "${tarball_path}"

  apply_patch_if_exists "${PATCHES_DIR}/${major_minor}/all/0001-cachyos-base-all.patch"
else
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] parse .SRCINFO in %s and download cachyos-*.tar.gz\n' "${FLAVOR_DIR}"
    major_minor="6.18"
  else
    pkgver="$(awk -F' = ' '/^\tpkgver = / {print $2; exit}' "${FLAVOR_DIR}/.SRCINFO")"
    src_url="$(awk -F' = ' '/^\tsource = https:\/\/github\.com\/CachyOS\/linux\/releases\/download\// && /\.tar\.(gz|xz|zst)$/ {print $2; exit}' "${FLAVOR_DIR}/.SRCINFO")"
    expected_b2="$(awk -F' = ' '/^\tb2sums = / {print $2; exit}' "${FLAVOR_DIR}/.SRCINFO")"
    if [[ -z "${src_url}" || -z "${pkgver}" ]]; then
      printf 'Error: failed to parse CachyOS tarball URL from %s/.SRCINFO\n' "${FLAVOR_DIR}" >&2
      exit 1
    fi
    major_minor="${pkgver%.*}"
    tarball_name="$(basename "${src_url}")"
    tarball_path="${WORK_DIR}/${tarball_name}"

    printf '==> Fetching CachyOS kernel %s (%s)\n' "${pkgver}" "${src_url}"
    curl -fsSL "${src_url}" -o "${tarball_path}"

    if [[ -n "${expected_b2}" && "${expected_b2}" != "SKIP" ]] && command -v b2sum >/dev/null 2>&1; then
      printf '==> Verifying BLAKE2b checksum...\n'
      printf '%s  %s\n' "${expected_b2}" "${tarball_path}" | b2sum -c -
    fi

    rm -rf "${SRC_DIR}"
    mkdir -p "${SRC_DIR}"
    tar -xf "${tarball_path}" --strip-components=1 -C "${SRC_DIR}"
    rm -f "${tarball_path}"
  fi
fi

if [[ "${CPUSCHED}" == "bore" ]]; then
  apply_patch_required "${PATCHES_DIR}/${major_minor}/sched/0001-bore-cachy.patch"
fi
apply_patch_if_exists "${PATCHES_DIR}/${major_minor}/misc/dkms-clang.patch"

printf '==> Kernel source ready: %s (scheduler: %s)\n' "${SRC_DIR}" "${CPUSCHED}"
