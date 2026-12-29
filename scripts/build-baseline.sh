#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

[[ "${CONFIRM_BASELINE_BUILD:-}" == "YES" ]] || {
  echo "Refusing to build. Set CONFIRM_BASELINE_BUILD=YES to opt into the unchanged baseline rebuild." >&2
  exit 2
}

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
SOURCE_DIR="$BUILD_ROOT/source"
TOPDIR="$BUILD_ROOT/rpmbuild"
OUTPUT_DIR="$BUILD_ROOT/artifacts"

"$ROOT/scripts/preflight-builder.sh"
mkdir -p "$SOURCE_DIR" "$TOPDIR/BUILD" "$TOPDIR/BUILDROOT" "$TOPDIR/RPMS" \
  "$TOPDIR/SOURCES" "$TOPDIR/SPECS" "$TOPDIR/SRPMS" "$OUTPUT_DIR"

dnf5 download --source --destdir "$SOURCE_DIR" "$SOURCE_PACKAGE_SPEC"
SRPM="$SOURCE_DIR/$SOURCE_RPM_FILENAME"
[[ -s "$SRPM" ]] || { echo "Expected SRPM not found: $SRPM" >&2; exit 1; }

actual_sha="$(sha256sum "$SRPM" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || {
  echo "Source checksum mismatch: expected $SOURCE_RPM_SHA256, got $actual_sha" >&2
  exit 1
}

signature_output="$(rpmkeys --checksig --verbose "$SRPM" 2>&1)" || {
  printf '%s\n' "$signature_output" >&2
  exit 1
}
printf '%s\n' "$signature_output"
printf '%s\n' "$signature_output" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || {
  echo "Expected signing-key fingerprint was not shown. Stop for independent key verification." >&2
  exit 1
}

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || {
  echo "Source NEVRA mismatch: expected $SOURCE_NEVRA, got $actual_nevra" >&2
  exit 1
}

# This is an unchanged baseline package rebuild, NOT a hardened kernel build.
# Build dependencies must have been prepared manually with scripts/prepare-builder.sh.
BUILD_JOBS="${BUILD_JOBS:-4}"
[[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "BUILD_JOBS must be a positive integer" >&2; exit 1; }
set -o pipefail
rpmbuild --rebuild --target aarch64 --define "_topdir $TOPDIR" --define "_smp_mflags -j$BUILD_JOBS" "$SRPM" \
  2>&1 | tee "$BUILD_ROOT/baseline-rpmbuild.log"

find "$TOPDIR/RPMS" -type f -name '*.rpm' -exec cp -t "$OUTPUT_DIR" {} +
compgen -G "$OUTPUT_DIR/*.rpm" >/dev/null || {
  echo "Build completed but no RPM artifacts were found" >&2
  exit 1
}

cat > "$OUTPUT_DIR/BUILD-METADATA.txt" <<EOF
Build type: unchanged Fedora Asahi baseline rebuild (NOT hardened)
Source NEVRA: $actual_nevra
Source RPM SHA-256: $actual_sha
Signing key fingerprint shown by rpmkeys: $RPM_SIGNING_KEY_FINGERPRINT
Architecture: aarch64
Fedora: $FEDORA_RELEASE
Runner kernel: $(uname -r)
Build timestamp UTC: $(date -u +%Y-%m-%dT%H:%M:%SZ)
EOF

{
  printf 'NEVRA\tSIZE_BYTES\tSHA256\n'
  while IFS= read -r -d '' rpm_file; do
    nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$rpm_file")"
    size="$(stat -c '%s' "$rpm_file")"
    digest="$(sha256sum "$rpm_file" | awk '{print $1}')"
    printf '%s\t%s\t%s\n' "$nevra" "$size" "$digest"
  done < <(find "$OUTPUT_DIR" -maxdepth 1 -type f -name '*.rpm' -print0 | sort -z)
} > "$OUTPUT_DIR/RPM-INVENTORY.tsv"

(
  cd "$OUTPUT_DIR"
  sha256sum ./*.rpm BUILD-METADATA.txt RPM-INVENTORY.tsv > SHA256SUMS
)

echo "Baseline RPM build completed. RPMs remain on the builder at $OUTPUT_DIR."
echo "The workflow uploads only small inventory/metadata files; no kernel RPMs are published."
echo "Do not install or publish these packages as a hardened release."
