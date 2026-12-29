#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

required=(
  README.md SECURITY.md manifests/source.env
  configs/README.md configs/observed-baseline-options.txt
  patches/README.md scripts/preflight-builder.sh scripts/build-baseline.sh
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

# Keep binary packages and signing material out of git history.
if [[ -d .git ]]; then
  if git ls-files | grep -E '(^|/)([^/]+\.(src\.)?rpm|[^/]+\.(pem|key|p12|pfx|gpg))$' >/dev/null; then
    echo "Unexpected RPM or signing material tracked in Git" >&2
    exit 1
  fi
fi

echo "Repository structure and shell scripts validated. No kernel build was run."
