#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

required=(
  README.md SECURITY.md manifests/source.env
  configs/README.md configs/observed-baseline-options.txt configs/hardening-candidates.txt
  patches/README.md scripts/preflight-builder.sh scripts/prepare-builder.sh
  scripts/build-baseline.sh scripts/capture-kernel-baseline.sh scripts/inspect-srpm-local.sh scripts/stage-local-srpm.sh scripts/container-baseline.sh scripts/run-container-baseline.sh scripts/run-local-baseline.sh scripts/inspect-source-rpm.sh scripts/inspect-storage-readonly.sh scripts/validate-repository.sh
  docs/HARDENING-PLAN.md docs/INSTALLATION.md docs/RECOVERY.md docs/RUNNER.md docs/SOURCE.md
  .github/workflows/validate.yml .github/workflows/build-baseline.yml
)
for path in "${required[@]}"; do
  [[ -s "$path" ]] || { echo "Missing or empty required file: $path" >&2; exit 1; }
done

for script in scripts/*.sh; do
  bash -n "$script"
done

source manifests/source.env
[[ "$SOURCE_RPM_SHA256" =~ ^[0-9a-f]{64}$ ]] || {
  echo "SOURCE_RPM_SHA256 is not a lowercase SHA-256 digest" >&2
  exit 1
}
[[ "$SOURCE_ARCH" == "aarch64" && "$FEDORA_RELEASE" == "44" ]] || {
  echo "Unexpected target platform in source manifest" >&2
  exit 1
}
[[ "$SOURCE_RPM_FILENAME" == "$SOURCE_NEVRA.rpm" ]] || {
  echo "Source RPM filename/NEVRA mismatch" >&2
  exit 1
}

# Keep binary packages and private signing material out of Git history.
if [[ -d .git ]]; then
  if git ls-files | grep -E '(^|/)([^/]+\.(src\.)?rpm|[^/]+\.(pem|key|p12|pfx|gpg))$' >/dev/null; then
    echo "Unexpected RPM or signing material tracked in Git" >&2
    exit 1
  fi
fi

echo "Repository structure and shell syntax validated. No kernel build was run."
