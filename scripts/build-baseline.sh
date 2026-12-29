#!/usr/bin/env bash
set -euo pipefail
[[ "${CONFIRM_BASELINE_BUILD:-}" == "YES" ]] || {
  echo "Refusing to compile. Set CONFIRM_BASELINE_BUILD=YES to opt into the unchanged baseline build." >&2
  exit 2
}
RUN_BUILD=YES exec "$(dirname -- "$0")/run-container-baseline.sh"
