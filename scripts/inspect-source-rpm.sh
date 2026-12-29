#!/usr/bin/env bash
set -euo pipefail
RUN_BUILD=NO exec "$(dirname -- "$0")/run-container-baseline.sh"
