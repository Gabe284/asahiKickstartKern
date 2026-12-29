#!/usr/bin/env bash
# Native local M1 baseline build helper. Audit-only is the safe default.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"

if [[ "${CONFIRM_BASELINE_BUILD:-}" == "YES" ]]; then
  export RUN_BUILD=YES
else
  export RUN_BUILD=NO
fi

export BUILD_ROOT
export MIN_CPUS="${MIN_CPUS:-2}"
export MIN_RAM_KIB="${MIN_RAM_KIB:-7340032}"
export MIN_AVAILABLE_KIB="${MIN_AVAILABLE_KIB:-524288}"
export MIN_SWAP_KIB="${MIN_SWAP_KIB:-8388608}"
export MIN_SWAP_FREE_KIB="${MIN_SWAP_FREE_KIB:-4194304}"
export MIN_FREE_BYTES="${MIN_FREE_BYTES:-100000000000}"
export BUILD_JOBS="${BUILD_JOBS:-1}"

echo "Native Fedora Asahi M1 build profile"
echo "Audit only: ${RUN_BUILD}"
echo "Compilation jobs: ${BUILD_JOBS}"
if [[ "$RUN_BUILD" == "YES" ]]; then
  echo "WARNING: this compiles an unchanged Fedora Asahi baseline, not the hardened kernel."
fi

bash "$ROOT/scripts/preflight-builder.sh"
bash "$ROOT/scripts/stage-local-srpm.sh"
bash "$ROOT/scripts/run-container-baseline.sh"
