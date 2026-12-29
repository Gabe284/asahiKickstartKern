#!/usr/bin/env bash
# Small, local source-RPM inspection. Extracts only the spec, patch changelog,
# and Fedora ARM64 16 KiB config; it does not unpack the full Linux tarball.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

WORK_DIR="${WORK_DIR:-$HOME/asahi-kicksecure}"
SRPM="$WORK_DIR/source/$SOURCE_RPM_FILENAME"
INSPECT_DIR="$WORK_DIR/inspect-local"

fail() { echo "LOCAL SOURCE INSPECTION FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "run this on the Fedora Asahi AArch64 host"
source /etc/os-release
[[ "${VERSION_ID:-}" == "44" && ( "${ID:-}" == "fedora" || "${ID:-}" == "fedora-asahi-remix" ) ]] || \
  fail "expected Fedora 44 or Fedora Asahi Remix 44, found ${ID:-unknown} ${VERSION_ID:-unknown}"
[[ -s "$SRPM" ]] || fail "expected source RPM not found: $SRPM"

for cmd in rpm rpmkeys rpm2cpio cpio sha256sum; do
  command -v "$cmd" >/dev/null || fail "required command missing: $cmd"
done

actual_sha="$(sha256sum "$SRPM" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || \
  fail "source RPM checksum mismatch: expected $SOURCE_RPM_SHA256, got $actual_sha"

signature_output="$(rpmkeys --checksig --verbose "$SRPM" 2>&1)" || {
  printf '%s\n' "$signature_output" >&2
  fail "RPM signature verification failed"
}
printf '%s\n' "$signature_output"
printf '%s\n' "$signature_output" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || \
  fail "expected COPR signing-key fingerprint not shown by rpmkeys"

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || \
  fail "source NEVRA mismatch: expected $SOURCE_NEVRA, got $actual_nevra"

mkdir -p "$INSPECT_DIR"
cd "$INSPECT_DIR"
rm -f kernel.spec Patchlist.changelog kernel-aarch64-16k-fedora.config   kernel.preprocessed.spec rpmspec-errors.txt SOURCE-AUDIT.txt
# RPM source payload members are stored with a leading "./". Match those
# exact archive names; bare basenames silently fail with GNU cpio.
rpm2cpio "$SRPM" | cpio -idm --quiet --no-absolute-filenames \
  './kernel.spec' './Patchlist.changelog' './kernel-aarch64-16k-fedora.config'

[[ -s kernel.spec ]] || fail "kernel.spec was not extracted"
[[ -s kernel-aarch64-16k-fedora.config ]] || fail "16 KB ARM64 config was not extracted"

{
  echo "Fedora Asahi local source RPM audit"
  echo "Source RPM: $SRPM"
  echo "Source NEVRA: $actual_nevra"
  echo "Source RPM SHA-256: $actual_sha"
  echo "RPM signature verification:"
  printf '%s\n' "$signature_output"
  echo
  echo "Selected source RPM payload inventory:"
  rpm -qpl "$SRPM" | grep -Ei '(^kernel\.spec$|Patchlist|\.patch$|kernel-aarch64-16k-fedora\.config|linux-7\.3\.9\.tar\.xz)' || true
  echo
  echo "Spec source, patch, conditional, flavor and phase directives:"
  grep -nE '^(Name|Version|Release|Epoch|Source[0-9]*|Patch[0-9]*):|^[[:space:]]*%(prep|build|install|check|files|package|bcond|define|global)|%patch' kernel.spec || true
  echo
  echo "Spec Asahi/Apple/ARM64/page-size/flavor references:"
  grep -nEi 'asahi|apple|dart|m1|16k|64k|aarch64|debug|rt|vanilla|flavor|variant' kernel.spec | head -400 || true
  echo
  echo "Patch changelog:"
  cat Patchlist.changelog 2>/dev/null || true
  echo
  echo "16 KB Fedora ARM64 config: selected security and Apple options:"
  grep -E '^CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|INIT_STACK_ALL_ZERO|KSTACK_ERASE|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|SECURITY_DMESG_RESTRICT|SECURITY_PERF_EVENTS_RESTRICT|SECURITY_TIOCSTI_RESTRICT|KFENCE|LIST_HARDENED|PAGE_TABLE_CHECK|RANDOMIZE_KSTACK_OFFSET_DEFAULT|APPLE|SOC_APPLE|APPLE_DART|DRM_APPLE|TYPEC|USB|BLUETOOTH)=' \
    kernel-aarch64-16k-fedora.config || true
  echo
  echo "Running host config: selected security options:"
  HOST_CONFIG="/boot/config-$(uname -r)"
  if [[ -r "$HOST_CONFIG" ]]; then
    grep -E '^CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|INIT_STACK_ALL_ZERO|KSTACK_ERASE|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|SECURITY_DMESG_RESTRICT|SECURITY_PERF_EVENTS_RESTRICT|SECURITY_TIOCSTI_RESTRICT|KFENCE|LIST_HARDENED|PAGE_TABLE_CHECK|RANDOMIZE_KSTACK_OFFSET_DEFAULT)=' \
      "$HOST_CONFIG" || true
    echo
    echo "Selected option differences (Fedora packaged config vs running host config):"
    diff -u kernel-aarch64-16k-fedora.config "$HOST_CONFIG" | \
      grep -E '^[+-]CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|INIT_STACK_ALL_ZERO|KSTACK_ERASE|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|SECURITY_DMESG_RESTRICT|SECURITY_PERF_EVENTS_RESTRICT|SECURITY_TIOCSTI_RESTRICT|KFENCE|LIST_HARDENED|PAGE_TABLE_CHECK|RANDOMIZE_KSTACK_OFFSET_DEFAULT)=' || true
  else
    echo "Host config unavailable at $HOST_CONFIG"
  fi
} > SOURCE-AUDIT.txt

if command -v rpmspec >/dev/null 2>&1; then
  : > kernel.preprocessed.spec
  : > rpmspec-errors.txt
  rpmspec -P --target aarch64 kernel.spec > kernel.preprocessed.spec 2> rpmspec-errors.txt || true
  {
    echo
    echo "Preprocessed spec package and phase headers:"
    grep -nE '^%(package|description|prep|build|install|check|files|clean)|^Name:|^Version:|^Release:|^Source[0-9]*:|^Patch[0-9]*:' \
      kernel.preprocessed.spec | head -400 || true
    if [[ -s rpmspec-errors.txt ]]; then
      echo
      echo "rpmspec preprocessing errors:"
      cat rpmspec-errors.txt
    fi
  } >> SOURCE-AUDIT.txt
else
  echo "rpmspec not installed; spec preprocessing was skipped." >> SOURCE-AUDIT.txt
fi

sha256sum kernel.spec Patchlist.changelog kernel-aarch64-16k-fedora.config \
  SOURCE-AUDIT.txt > SOURCE-AUDIT-SHA256SUMS

echo
echo "LOCAL SOURCE INSPECTION COMPLETE"
echo "Report: $INSPECT_DIR/SOURCE-AUDIT.txt"
echo "Preprocessed spec: $INSPECT_DIR/kernel.preprocessed.spec"
echo "Only three small SRPM files were extracted. The full Linux source archive was not unpacked."
