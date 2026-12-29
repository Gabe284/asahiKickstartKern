#!/usr/bin/env bash
set -Eeuo pipefail

RUN_BUILD="${1:-NO}"
[[ "$RUN_BUILD" == "YES" || "$RUN_BUILD" == "NO" ]] || {
  echo "Container invocation must pass YES or NO" >&2
  exit 2
}

DNF_CACHE=/work/dnf-cache
SOURCE_DIR=/work/source
AUDIT_DIR=/work/source-audit
TOPDIR=/work/rpmbuild
OUTPUT_DIR=/work/artifacts
mkdir -p "$DNF_CACHE" "$SOURCE_DIR" "$AUDIT_DIR" "$OUTPUT_DIR"

echo "========== PERSISTENT BUILD CACHE =========="
echo "DNF cache: $DNF_CACHE (mounted from persistent scratch storage)"
mkdir -p "$DNF_CACHE"
du -sh "$DNF_CACHE" "$SOURCE_DIR" 2>/dev/null || true

echo "========== CONTAINER BUILD ENVIRONMENT =========="
[[ "$(uname -m)" == "aarch64" ]] || {
  echo "Fedora container architecture is not aarch64: $(uname -m)" >&2
  exit 1
}
cat /etc/fedora-release

dnf5 --setopt=cachedir="$DNF_CACHE" --setopt=keepcache=True --setopt=metadata_expire=6h --assumeyes install \
  dnf5-plugins rpm-build rpmdevtools cpio gcc make git findutils xz tar \
  python3 util-linux coreutils gnupg2 curl

echo
echo "========== ENABLE ASAHI KERNEL COPR =========="
dnf5 --setopt=cachedir="$DNF_CACHE" --setopt=keepcache=True --setopt=metadata_expire=6h --assumeyes copr enable @asahi/kernel

repo_file="$(grep -RlF "[$COPR_REPO_ID]" /etc/yum.repos.d /etc/dnf/repos.d 2>/dev/null | head -n 1 || true)"
[[ -n "$repo_file" ]] || {
  echo "Could not find the enabled repository file for $COPR_REPO_ID" >&2
  exit 1
}
gpgkey_ref="$(awk -v section="[$COPR_REPO_ID]" '
  /^\[/ { inrepo = ($0 == section); next }
  inrepo && /^gpgkey=/ { sub(/^gpgkey=/, ""); print; exit }
' "$repo_file")"
[[ -n "$gpgkey_ref" ]] || {
  echo "The Asahi COPR repository has no gpgkey setting" >&2
  exit 1
}

case "$gpgkey_ref" in
  file://*) key_file="${gpgkey_ref#file://}" ;;
  https://*)
    key_file=/work/asahi-kernel-copr-pubkey.gpg
    curl --fail --location --silent --show-error "$gpgkey_ref" --output "$key_file"
    ;;
  *)
    echo "Unsupported COPR public-key reference: $gpgkey_ref" >&2
    exit 1
    ;;
esac

[[ -r "$key_file" ]] || { echo "COPR key file not readable: $key_file" >&2; exit 1; }
actual_fingerprint="$(gpg --batch --show-keys --with-colons "$key_file" | awk -F: '$1 == "fpr" { print toupper($10); exit }')"
expected_fingerprint="$(printf '%s' "$RPM_SIGNING_KEY_FINGERPRINT" | tr '[:lower:]' '[:upper:]')"
[[ "$actual_fingerprint" == "$expected_fingerprint" ]] || {
  echo "COPR key fingerprint mismatch: expected $expected_fingerprint, got ${actual_fingerprint:-none}" >&2
  exit 1
}
rpmkeys --import "$key_file"
echo "Verified COPR public-key fingerprint: $actual_fingerprint"

echo
echo "========== DOWNLOAD PINNED FEDORA ASAHI SRPM =========="
SRPM="$SOURCE_DIR/$SOURCE_RPM_FILENAME"
if [[ ! -s "$SRPM" ]]; then
  echo "No staged source RPM found; retrieving the pinned SRPM from COPR..."
  dnf5 --setopt=cachedir="$DNF_CACHE" --setopt=keepcache=True --setopt=metadata_expire=6h download --source --destdir "$SOURCE_DIR" "$SOURCE_PACKAGE_SPEC"
fi
[[ -s "$SRPM" ]] || { echo "Expected SRPM missing: $SRPM" >&2; exit 1; }

actual_sha="$(sha256sum "$SRPM" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || {
  echo "SRPM SHA-256 mismatch: expected $SOURCE_RPM_SHA256 got $actual_sha" >&2
  exit 1
}
sig="$(rpmkeys --checksig --verbose "$SRPM" 2>&1)" || {
  printf '%s\n' "$sig" >&2
  exit 1
}
printf '%s\n' "$sig"
printf '%s\n' "$sig" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || {
  echo "SRPM was not verified against the expected COPR key" >&2
  exit 1
}
actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || {
  echo "SRPM NEVRA mismatch: expected $SOURCE_NEVRA got $actual_nevra" >&2
  exit 1
}

echo
echo "========== SOURCE RPM INVENTORY =========="
rpm -qpl "$SRPM" > "$AUDIT_DIR/SOURCE-RPM-FILES.txt"
cat "$AUDIT_DIR/SOURCE-RPM-FILES.txt"

echo
echo "========== EXTRACT SOURCE RPM PAYLOAD =========="
rm -f "$AUDIT_DIR/kernel.preprocessed.spec" "$AUDIT_DIR/rpmspec-errors.txt"
(
  cd "$AUDIT_DIR"
  rpm2cpio "$SRPM" | cpio -idmu --quiet --no-absolute-filenames
)
[[ -s "$AUDIT_DIR/kernel.spec" ]] || { echo "kernel.spec missing in SRPM" >&2; exit 1; }
[[ -s "$AUDIT_DIR/kernel-aarch64-16k-fedora.config" ]] || {
  echo "Fedora ARM64 16 KB config missing in SRPM" >&2
  exit 1
}

{
  echo "Fedora Asahi kernel source audit"
  echo "Source NEVRA: $actual_nevra"
  echo "Source RPM SHA-256: $actual_sha"
  echo "COPR key fingerprint: $actual_fingerprint"
  echo "RPM signature check: $sig"
  echo
  echo "Spec source/patch/condition/build phase directives:"
  grep -nE '^(Name|Version|Release|Epoch|Source[0-9]*|Patch[0-9]*):|^[[:space:]]*%(prep|build|install|check|files|package|bcond|define|global)|%patch' \
    "$AUDIT_DIR/kernel.spec" || true
  echo
  echo "Asahi/Apple/ARM64/page-size/flavor references:"
  grep -nEi 'asahi|apple|dart|m1|16k|64k|aarch64|debug|rt|vanilla|flavor|variant' \
    "$AUDIT_DIR/kernel.spec" | head -500 || true
  echo
  echo "Patch changelog:"
  cat "$AUDIT_DIR/Patchlist.changelog" 2>/dev/null || true
  echo
  echo "16 KB ARM64 config: security and Apple-related options:"
  grep -E '^CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|KFENCE|APPLE|SOC_APPLE|APPLE_DART|DRM_APPLE|TYPEC|USB|BLUETOOTH)=' \
    "$AUDIT_DIR/kernel-aarch64-16k-fedora.config" || true
} > "$AUDIT_DIR/SOURCE-AUDIT.txt"

if command -v rpmspec >/dev/null 2>&1; then
  : > "$AUDIT_DIR/kernel.preprocessed.spec"
  : > "$AUDIT_DIR/rpmspec-errors.txt"
  rpmspec -P --target aarch64 "$AUDIT_DIR/kernel.spec" \
    > "$AUDIT_DIR/kernel.preprocessed.spec" 2> "$AUDIT_DIR/rpmspec-errors.txt" || {
      echo "rpmspec preprocessing failed; inspect rpmspec-errors.txt." >> "$AUDIT_DIR/SOURCE-AUDIT.txt"
    }
  if [[ -s "$AUDIT_DIR/kernel.preprocessed.spec" ]]; then
    {
      echo
      echo "Preprocessed spec package and phase headers:"
      grep -nE '^%(package|description|prep|build|install|check|files|clean)|^Name:|^Version:|^Release:|^Source[0-9]*:|^Patch[0-9]*:' \
        "$AUDIT_DIR/kernel.preprocessed.spec" | head -600 || true
    } >> "$AUDIT_DIR/SOURCE-AUDIT.txt"
  fi
fi

(
  cd "$AUDIT_DIR"
  sha256sum kernel.spec Patchlist.changelog kernel-aarch64-16k-fedora.config \
    SOURCE-RPM-FILES.txt SOURCE-AUDIT.txt > SOURCE-AUDIT-SHA256SUMS
)

echo
echo "SOURCE AUDIT COMPLETE"
echo "Report: $AUDIT_DIR/SOURCE-AUDIT.txt"
echo "Preprocessed spec: $AUDIT_DIR/kernel.preprocessed.spec"
echo "Full source RPM payload: $AUDIT_DIR"

if [[ "$RUN_BUILD" == "YES" ]]; then
  echo
  echo "========== INSTALL RPM BUILD REQUIRES IN CONTAINER =========="
  dnf5 --setopt=cachedir="$DNF_CACHE" --setopt=keepcache=True --setopt=metadata_expire=6h builddep --assumeyes "$SRPM"

  mkdir -p "$TOPDIR/BUILD" "$TOPDIR/BUILDROOT" "$TOPDIR/RPMS" \
    "$TOPDIR/SOURCES" "$TOPDIR/SPECS" "$TOPDIR/SRPMS"
  BUILD_JOBS="${BUILD_JOBS:-1}"
  [[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "Invalid BUILD_JOBS" >&2; exit 2; }

  echo
  echo "========== BUILD UNMODIFIED FEDORA ASAHI BASELINE =========="
  echo "This is a baseline reproducibility build, not a hardened kernel."
  rpmbuild --rebuild --target aarch64 --define "_topdir $TOPDIR" \
    --define "_smp_mflags -j$BUILD_JOBS" "$SRPM" \
    2>&1 | tee /work/baseline-rpmbuild.log

  find "$TOPDIR/RPMS" -type f -name '*.rpm' -exec cp -t "$OUTPUT_DIR" {} +
  compgen -G "$OUTPUT_DIR/*.rpm" >/dev/null || {
    echo "Build completed but no RPM artifacts were found" >&2
    exit 1
  }

  cat > "$OUTPUT_DIR/BUILD-METADATA.txt" <<EOF
Build type: unchanged Fedora Asahi baseline rebuild (NOT hardened)
Source NEVRA: $actual_nevra
Source RPM SHA-256: $actual_sha
COPR key fingerprint: $actual_fingerprint
Architecture: aarch64
Fedora: $FEDORA_RELEASE
Build jobs: $BUILD_JOBS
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

  echo
  echo "BASELINE BUILD COMPLETED"
  echo "RPMs are stored on the scratch SSD at $OUTPUT_DIR"
  echo "Do not install this unchanged baseline as the finished hardened kernel."
else
  echo
  echo "Audit-only mode: kernel compilation was not requested."
fi
