#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
SOURCE_DIR="$BUILD_ROOT/source"
AUDIT_DIR="$BUILD_ROOT/source-audit"
SRPM="$SOURCE_DIR/$SOURCE_RPM_FILENAME"

fail() { echo "SOURCE AUDIT FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "source audit must run on AArch64 builder"
source /etc/os-release
[[ "${ID:-}" == "fedora" && "${VERSION_ID:-}" == "44" ]] || fail "source audit requires Fedora 44"
[[ -s "$SRPM" ]] || fail "SRPM missing; run scripts/prepare-builder.sh first"

actual_sha="$(sha256sum "$SRPM" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || fail "SRPM checksum mismatch"

sig="$(rpmkeys --checksig --verbose "$SRPM" 2>&1)" || {
  printf '%s\n' "$sig" >&2
  fail "SRPM signature verification failed"
}
printf '%s\n' "$sig" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || \
  fail "expected RPM signing fingerprint not present"

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || fail "source NEVRA mismatch: $actual_nevra"

mkdir -p "$AUDIT_DIR"
cd "$AUDIT_DIR"
rm -f kernel.preprocessed.spec rpmspec-errors.txt
# Extract the signed SRPM payload into the dedicated scratch volume. This is
# about 163 MiB of source/config files; the kernel tarball remains compressed.
# The RPM payload is not unpacked into a Linux source tree at this stage.
rpm2cpio "$SRPM" | cpio -idmu --quiet --no-absolute-filenames

[[ -s kernel.spec ]] || fail "kernel.spec missing from SRPM"
[[ -s kernel-aarch64-16k-fedora.config ]] || fail "16 KB ARM64 Fedora config missing from SRPM"

{
  echo "Asahi Fedora kernel source audit"
  echo "Source NEVRA: $actual_nevra"
  echo "Source RPM SHA-256: $actual_sha"
  echo "RPM signature check:"
  printf '%s\n' "$sig"
  echo
  echo "Source RPM file inventory:"
  rpm -qpl "$SRPM"
  echo
  echo "Kernel spec source, patch, condition and phase directives:"
  grep -nE '^(Name|Version|Release|Epoch|Source[0-9]*|Patch[0-9]*):|^[[:space:]]*%(prep|build|install|check|files|package|bcond|define|global)|%patch' kernel.spec || true
  echo
  echo "Kernel spec Asahi/Apple/ARM64/page-size/flavor references:"
  grep -nEi 'asahi|apple|dart|m1|16k|64k|aarch64|debug|rt|vanilla|flavor|variant' kernel.spec | head -400 || true
  echo
  echo "Patch changelog:"
  cat Patchlist.changelog 2>/dev/null || true
  echo
  echo "16 KB ARM64 config security and Asahi-relevant options:"
  grep -E '^CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|KFENCE|APPLE|SOC_APPLE|APPLE_DART|DRM_APPLE|TYPEC|USB|BLUETOOTH)=' \
    kernel-aarch64-16k-fedora.config || true
} > SOURCE-AUDIT.txt

if command -v rpmspec >/dev/null 2>&1; then
  : > kernel.preprocessed.spec
  : > rpmspec-errors.txt
  rpmspec -P kernel.spec > kernel.preprocessed.spec 2> rpmspec-errors.txt || {
    echo "rpmspec preprocessing failed; retaining error log for manual spec review." >> SOURCE-AUDIT.txt
    cat rpmspec-errors.txt >> SOURCE-AUDIT.txt
  }
  if [[ -s kernel.preprocessed.spec ]]; then
    {
      echo
      echo "Preprocessed spec package and phase headers:"
      grep -nE '^%(package|description|prep|build|install|check|files|clean)|^Name:|^Version:|^Release:|^Source[0-9]*:|^Patch[0-9]*:' kernel.preprocessed.spec | head -500 || true
    } >> SOURCE-AUDIT.txt
  fi
fi

sha256sum kernel.spec Patchlist.changelog kernel-aarch64-16k-fedora.config SOURCE-AUDIT.txt \
  > SOURCE-AUDIT-SHA256SUMS

echo "SOURCE AUDIT COMPLETE"
echo "Audit directory: $AUDIT_DIR"
echo "Report: $AUDIT_DIR/SOURCE-AUDIT.txt"
echo "Preprocessed spec: $AUDIT_DIR/kernel.preprocessed.spec (when available)"
echo "No build or installation was performed."
