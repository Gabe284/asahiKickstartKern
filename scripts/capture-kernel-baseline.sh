#!/usr/bin/env bash
# Capture the running Fedora Asahi kernel configuration for a later reviewed
# hardening diff. Writes only small text files inside this repository.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname -m)" == "aarch64" ]] || {
  echo "This capture is intended for the AArch64 Asahi host." >&2
  exit 1
}
source /etc/os-release
[[ "${VERSION_ID:-}" == "44" && ( "${ID:-}" == "fedora" || "${ID:-}" == "fedora-asahi-remix" ) ]] || {
  echo "Expected Fedora 44 or Fedora Asahi Remix 44; found ${ID:-unknown} ${VERSION_ID:-unknown}"
  exit 1
}

KREL="$(uname -r)"
PAGE_SIZE="$(getconf PAGESIZE)"
[[ "$PAGE_SIZE" == "16384" ]] || {
  echo "Expected 16 KiB pages; current page size is $PAGE_SIZE bytes." >&2
  exit 1
}

CONFIG_PATH="/boot/config-$KREL"
DEST="$ROOT/configs/fedora-asahi-$KREL.config"
META="$ROOT/configs/fedora-asahi-$KREL.host.txt"

[[ ! -e "$DEST" && ! -e "$META" ]] || {
  echo "Capture already exists. Refusing to overwrite: $DEST or $META" >&2
  echo "Review the existing capture or move it aside before capturing again." >&2
  exit 2
}

if [[ -r "$CONFIG_PATH" ]]; then
  install -m 0644 "$CONFIG_PATH" "$DEST"
elif [[ -r /proc/config.gz ]]; then
  zcat /proc/config.gz > "$DEST"
  chmod 0644 "$DEST"
else
  echo "No readable $CONFIG_PATH or /proc/config.gz; cannot capture the full config." >&2
  exit 1
fi

grep -qx 'CONFIG_ARM64_16K_PAGES=y' "$DEST" || {
  rm -f "$DEST"
  echo "Captured config does not enable CONFIG_ARM64_16K_PAGES=y; refusing capture." >&2
  exit 1
}

{
  echo "Fedora Asahi host kernel capture"
  echo "Captured UTC: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Kernel release: $KREL"
  echo "Architecture: $(uname -m)"
  echo "Page size: $PAGE_SIZE"
  echo "Fedora: $(cat /etc/fedora-release)"
  echo "Owning RPM: $(rpm -qf "/boot/vmlinuz-$KREL" 2>/dev/null || true)"
  echo "SELinux: $(getenforce 2>/dev/null || echo unavailable)"
  echo "Kernel lockdown: $(cat /sys/kernel/security/lockdown 2>/dev/null || echo unavailable)"
  echo
  echo "Installed Asahi kernel packages:"
  rpm -qa 'kernel-16k*' | sort
  echo
  echo "Selected security options:"
  grep -E '^CONFIG_(ARM64_16K_PAGES|ARM64_PTR_AUTH|ARM64_PTR_AUTH_KERNEL|RANDOMIZE_BASE|STACKPROTECTOR_STRONG|BPF_UNPRIV_DEFAULT_OFF|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_FORCE|SECURITY_SELINUX|INIT_ON_ALLOC_DEFAULT_ON|INIT_ON_FREE_DEFAULT_ON|INIT_STACK_ALL_ZERO|KSTACK_ERASE|FORTIFY_SOURCE|HARDENED_USERCOPY|STRICT_KERNEL_RWX|STRICT_MODULE_RWX|SLAB_FREELIST_RANDOM|SLAB_FREELIST_HARDENED|SECURITY_YAMA|SECURITY_LOCKDOWN_LSM|SECURITY_LANDLOCK|SECURITY_DMESG_RESTRICT|SECURITY_PERF_EVENTS_RESTRICT|SECURITY_TIOCSTI_RESTRICT|KFENCE|LIST_HARDENED|PAGE_TABLE_CHECK|RANDOMIZE_KSTACK_OFFSET_DEFAULT)=' \
    "$DEST" || true
  echo
  echo "Config SHA-256:"
  sha256sum "$DEST"
} > "$META"

echo "KERNEL CONFIG CAPTURED"
echo "Config: $DEST"
echo "Metadata: $META"
echo "Review both files before committing them to the private repository."
