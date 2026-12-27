#!/usr/bin/env bash
# Configure Yuno OS kernel using hardware-profile/my_lsmod.txt + live-safe safelist
# + Tiger Lake-UP3 + Gaming fragments. Never guess-prune kernel drivers (AGENTS.md).
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

SRC_DIR="${SCRIPT_DIR}/work/linux-src"
LSMOD_FILE="${REPO_ROOT}/hardware-profile/my_lsmod.txt"
FRAG_TIGERLAKE="${SCRIPT_DIR}/fragments/yuno-tigerlake.config"
FRAG_LIVESAFE="${SCRIPT_DIR}/fragments/yuno-live-safe.config"
FRAG_GAMING="${SCRIPT_DIR}/fragments/yuno-gaming.config"
BASE_CONFIG=""
CPUSCHED="${CPUSCHED:-bore}"
DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Generate .config with optional MSI localmodconfig pruning and merge
Yuno OS fragments (yuno-tigerlake.config + yuno-live-safe.config + yuno-gaming.config).

Options:
  --src <dir>           Kernel source directory (default: ${SRC_DIR})
  --lsmod <file>        Path to lsmod dump (default: ${LSMOD_FILE})
  --base-config <file>  Optional seed .config (defaults to work/cachyos-base.config if present)
  --sched <name>        CPU scheduler: bore or eevdf (default: ${CPUSCHED})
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
    --sched)
      CPUSCHED="${2:?Missing value for --sched}"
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

for req_file in "${LSMOD_FILE}" "${FRAG_TIGERLAKE}" "${FRAG_LIVESAFE}" "${FRAG_GAMING}"; do
  if [[ ! -f "${req_file}" ]]; then
    printf 'Error: required file not found: %s\n' "${req_file}" >&2
    exit 1
  fi
done

if [[ -z "${BASE_CONFIG}" && -f "${SCRIPT_DIR}/work/cachyos-base.config" ]]; then
  BASE_CONFIG="${SCRIPT_DIR}/work/cachyos-base.config"
fi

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

# Avoid pruning against an unrelated machine's dump. Enable localmodconfig
# when the capture includes the MSI AX201 wireless stack (iwlwifi);
# yuno-tigerlake.config explicitly restores iwlmvm right after pruning.
if ! grep -q '^iwlwifi[[:space:]]' "${LSMOD_FILE}"; then
  printf '==> Skipping localmodconfig (no iwlwifi in %s). Keeping seed drivers.\n' "${LSMOD_FILE}"
elif [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] yes "" | make -C %s LLVM=1 LLVM_IAS=1 LSMOD=%s localmodconfig\n' "${SRC_DIR}" "${LSMOD_FILE}"
else
  printf '==> Applying localmodconfig from %s\n' "${LSMOD_FILE}"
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
printf '    - %s\n' "${FRAG_TIGERLAKE}"
printf '    - %s\n' "${FRAG_LIVESAFE}"
printf '    - %s\n' "${FRAG_GAMING}"
if [[ "${DRY_RUN}" -eq 1 ]]; then
  printf '[dry-run] (cd %s && ./scripts/kconfig/merge_config.sh -m .config %s %s %s)\n' \
    "${SRC_DIR}" "${FRAG_TIGERLAKE}" "${FRAG_LIVESAFE}" "${FRAG_GAMING}"
else
  (
    cd "${SRC_DIR}"
    ./scripts/kconfig/merge_config.sh -m .config "${FRAG_TIGERLAKE}" "${FRAG_LIVESAFE}" "${FRAG_GAMING}"
  )
fi

if [[ "${DRY_RUN}" -eq 0 ]]; then
  if [[ "${CPUSCHED}" == "bore" ]]; then
    "${SRC_DIR}/scripts/config" --file "${SRC_DIR}/.config" --enable SCHED_BORE
  else
    "${SRC_DIR}/scripts/config" --file "${SRC_DIR}/.config" --disable SCHED_BORE
  fi
fi

printf '==> Resolving dependencies with olddefconfig (Clang/LLVM)\n'
run_cmd make -C "${SRC_DIR}" LLVM=1 LLVM_IAS=1 olddefconfig

if [[ "${DRY_RUN}" -eq 0 ]]; then
  if [[ "${CPUSCHED}" == "bore" ]] && ! grep -q '^CONFIG_SCHED_BORE=y$' "${SRC_DIR}/.config"; then
    printf 'Error: CONFIG_SCHED_BORE=y was not resolved in %s/.config\n' "${SRC_DIR}" >&2
    exit 1
  fi
  for sym in CONFIG_BLK_DEV_LOOP CONFIG_SQUASHFS CONFIG_OVERLAY_FS CONFIG_DRM_VMWGFX; do
    if ! grep -q "^${sym}=[ym]$" "${SRC_DIR}/.config"; then
      printf 'Error: required safelist option %s dropped after olddefconfig\n' "${sym}" >&2
      exit 1
    fi
  done
fi

printf '==> Kernel configuration complete: %s/.config\n' "${SRC_DIR}"
