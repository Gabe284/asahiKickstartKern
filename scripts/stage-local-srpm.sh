#!/usr/bin/env bash
# Copy the user's already-downloaded Fedora Asahi SRPM to scratch storage after
# rechecking checksum, NEVRA and signature. The original file is never modified.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

WORK_DIR="${WORK_DIR:-$HOME/asahi-kicksecure}"
BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
SOURCE_DIR="$BUILD_ROOT/source"
SOURCE_FILE="$WORK_DIR/source/$SOURCE_RPM_FILENAME"
DEST_FILE="$SOURCE_DIR/$SOURCE_RPM_FILENAME"

fail() { echo "SOURCE STAGING FAILED: $*" >&2; exit 1; }

[[ -s "$SOURCE_FILE" ]] || fail "local source RPM not found: $SOURCE_FILE"
for cmd in rpm rpmkeys sha256sum install; do
  command -v "$cmd" >/dev/null || fail "required command missing: $cmd"
done

actual_sha="$(sha256sum "$SOURCE_FILE" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || \
  fail "local source RPM checksum mismatch: expected $SOURCE_RPM_SHA256, got $actual_sha"

signature_output="$(rpmkeys --checksig --verbose "$SOURCE_FILE" 2>&1)" || {
  printf '%s\n' "$signature_output" >&2
  fail "local RPM signature verification failed"
}
printf '%s\n' "$signature_output"
printf '%s\n' "$signature_output" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || \
  fail "expected COPR signing-key fingerprint not shown by rpmkeys"

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SOURCE_FILE")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || \
  fail "source NEVRA mismatch: expected $SOURCE_NEVRA, got $actual_nevra"

mkdir -p "$SOURCE_DIR"
if [[ -e "$DEST_FILE" ]]; then
  existing_sha="$(sha256sum "$DEST_FILE" | awk '{print $1}')"
  [[ "$existing_sha" == "$SOURCE_RPM_SHA256" ]] || \
    fail "a different file already exists at $DEST_FILE; refusing to overwrite it"
else
  install -m 0644 "$SOURCE_FILE" "$DEST_FILE"
fi

staged_sha="$(sha256sum "$DEST_FILE" | awk '{print $1}')"
[[ "$staged_sha" == "$SOURCE_RPM_SHA256" ]] || fail "staged copy checksum mismatch"

echo "SOURCE RPM STAGED"
echo "Original (untouched): $SOURCE_FILE"
echo "Scratch copy: $DEST_FILE"
echo "SHA-256: $staged_sha"
