#!/usr/bin/env bash
# Configure Yuno OS kernel using hardware-profile/my_lsmod.txt + live-safe safelist
# and Comet Lake-H fragment. Never guess-prune kernel drivers (AGENTS.md).
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

SRC_DIR="${SCRIPT_DIR}/work/linux-src"
LSMOD_FILE="${REPO_ROOT}/hardware-profile/my_lsmod.txt"
FRAG_COMETLAKE="${SCRIPT_DIR}/fragments/yuno-cometlake.config"
FRAG_LIVESAFE="${SCRIPT_DIR}/fragments/yuno-live-safe.config"
BASE_CONFIG=""
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Generate .config from hardware-profile/my_lsmod.txt (localmodconfig) and merge
Yuno OS fragments (yuno-cometlake.config + yuno-live-safe.config).

Options:
  --src <dir>           Kernel source directory (default: ${SRC_DIR})
  --lsmod <file>        Path to lsmod dump (default: ${LSMOD_FILE})
  --base-config <file>  Optional seed .config (e.g. Debian or CachyOS config)
  --dry-run             Print actions without modifying kernel source
  -h, --help            Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --src)
      SRC_DIR="${2:?Missing value for --src}"
      shift 2
      ;;
    --lsmod)
      LSMOD_FILE="${2:?Missing value for --lsmod}"
      shift 2
      ;;
    --base-config)
      BASE_CONFIG="${2:?Missing value for --base-config}"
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

for req_file in "${LSMOD_FILE}" "${FRAG_COMETLAKE}" "${FRAG_LIVESAFE}"; do
  if [[ ! -f "${req_file}" ]]; then
    printf 'Error: required file not found: %s\n' "${req_file}" >&2
    exit 1
  fi
done

if [[ "${DRY_RUN}" -eq 0 ]]; then
  if [[ ! -f "${SRC_DIR}/Makefile" ]]; then
    printf 'Error: kernel source Makefile not found in %s\n' "${SRC_DIR}" >&2
    exit 1
  fi
  if [[ ! -x "${SRC_DIR}/scripts/kconfig/merge_config.sh" ]]; then
    printf 'Error: merge_config.sh not found/executable in %s\n' "${SRC_DIR}" >&2
    exit 1
  fi
fi

run_cmd() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

if [[ -n "${BASE_CONFIG}" ]]; then
  if [[ ! -f "${BASE_CONFIG}" ]]; then
    printf 'Error: base config not found: %s\n' "${BASE_CONFIG}" >&2
    exit 1
  fi
  printf '==> Seeding .config from %s\n' "${BASE_CONFIG}"
  run_cmd cp "${BASE_CONFIG}" "${SRC_DIR}/.config"
elif [[ "${DRY_RUN}" -eq 0 && ! -f "${SRC_DIR}/.config" ]]; then
  printf '==> No .config present; starting from defconfig\n'
  run_cmd make -C "${SRC_DIR}" LLVM=1 LLVM_IAS=1 defconfig
fi

printf '==> Applying localmodconfig from %s\n' "${LSMOD_FILE}"
# Using yes "" feeds default answers for newly exposed symbols safely; disable
# pipefail locally so yes receiving SIGPIPE (exit 141) does not abort the script.
if [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] yes "" | make -C %s LLVM=1 LLVM_IAS=1 LSMOD=%s localmodconfig\n' "${SRC_DIR}" "${LSMOD_FILE}"
else
  set +o pipefail
  yes "" | make -C "${SRC_DIR}" LLVM=1 LLVM_IAS=1 LSMOD="${LSMOD_FILE}" localmodconfig
  lmc_status="${PIPESTATUS[1]}"
  set -o pipefail
  if [[ "${lmc_status}" -ne 0 ]]; then
    printf 'Error: localmodconfig failed with exit status %s\n' "${lmc_status}" >&2
    exit "${lmc_status}"
  fi
fi

printf '==> Merging fragments:\n'
printf '    - %s\n' "${FRAG_COMETLAKE}"
printf '    - %s\n' "${FRAG_LIVESAFE}"
if [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] (cd %s && ./scripts/kconfig/merge_config.sh -m .config %s %s)\n' \
    "${SRC_DIR}" "${FRAG_COMETLAKE}" "${FRAG_LIVESAFE}"
else
  (
    cd "${SRC_DIR}"
    ./scripts/kconfig/merge_config.sh -m .config "${FRAG_COMETLAKE}" "${FRAG_LIVESAFE}"
  )
fi

printf '==> Resolving dependencies with olddefconfig (Clang/LLVM)\n'
run_cmd make -C "${SRC_DIR}" LLVM=1 LLVM_IAS=1 olddefconfig

printf '==> Kernel configuration complete: %s/.config\n' "${SRC_DIR}"
