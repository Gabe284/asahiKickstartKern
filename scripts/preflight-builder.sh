#!/usr/bin/env bash
set -euo pipefail

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
MIN_FREE_BYTES="${MIN_FREE_BYTES:-100000000000}"
MIN_RAM_KIB="${MIN_RAM_KIB:-14680064}" # 14 GiB
MIN_CPUS="${MIN_CPUS:-4}"
MIN_SWAP_KIB="${MIN_SWAP_KIB:-0}"
MIN_SWAP_FREE_KIB="${MIN_SWAP_FREE_KIB:-0}"

fail() { echo "PREFLIGHT FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "runner architecture must be aarch64"

source /etc/os-release
[[ "${ID:-}" == "fedora" && "${VERSION_ID:-}" == "44" ]] || \
  fail "runner must be Fedora 44 (found ID=${ID:-unknown}, VERSION_ID=${VERSION_ID:-unknown})"

cpus="$(nproc)"
(( cpus >= MIN_CPUS )) || fail "need at least ${MIN_CPUS} CPUs; found $cpus"

ram_kib="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
(( ram_kib >= MIN_RAM_KIB )) || fail "need at least $((MIN_RAM_KIB / 1024 / 1024)) GiB RAM; found $((ram_kib / 1024 / 1024)) GiB"

if (( MIN_SWAP_KIB > 0 )); then
  swap_total_kib="$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)"
  swap_free_kib="$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)"
  (( swap_total_kib >= MIN_SWAP_KIB )) || fail "need at least $((MIN_SWAP_KIB / 1024 / 1024)) GiB configured swap"
  (( swap_free_kib >= MIN_SWAP_FREE_KIB )) || fail "need at least $((MIN_SWAP_FREE_KIB / 1024 / 1024)) GiB currently free swap"
fi

mkdir -p "$BUILD_ROOT"
mount_target="$(findmnt -n -o TARGET --target "$BUILD_ROOT")"
[[ "$mount_target" == "$BUILD_ROOT" ]] || \
  fail "$BUILD_ROOT must be a dedicated mounted filesystem, not a directory on the OS volume"

fs_type="$(findmnt -n -o FSTYPE --target "$BUILD_ROOT")"
case "$fs_type" in
  ext4|xfs|btrfs) ;;
  *) fail "unsupported build filesystem '$fs_type'; use ext4, xfs or btrfs" ;;
esac

[[ -w "$BUILD_ROOT" ]] || fail "runner user cannot write to $BUILD_ROOT"
free_bytes="$(df -PB1 "$BUILD_ROOT" | awk 'END {print $4}')"
(( free_bytes >= MIN_FREE_BYTES )) || \
  fail "need at least 100 GB free at $BUILD_ROOT; found $((free_bytes / 1000000000)) GB"

for command_name in dnf5 rpmbuild rpmkeys rpmdev-setuptree rpm2cpio cpio sha256sum rpmspec gcc make git xz; do
  command -v "$command_name" >/dev/null || fail "required command missing: $command_name"
done

dnf5 download --help >/dev/null 2>&1 || fail "DNF5 download plugin is unavailable"
dnf5 builddep --help >/dev/null 2>&1 || fail "DNF5 builddep plugin is unavailable"
dnf5 repolist --enabled | grep -Fq 'group_asahi:kernel' || \
  fail "the enabled @asahi/kernel COPR repository was not found"

echo "PREFLIGHT PASSED"
echo "Architecture: $(uname -m)"
echo "Fedora: ${VERSION_ID}"
echo "CPUs: $cpus"
echo "RAM: $((ram_kib / 1024 / 1024)) GiB"
if (( MIN_SWAP_KIB > 0 )); then
  echo "Swap total/free: $((swap_total_kib / 1024 / 1024))/$((swap_free_kib / 1024 / 1024)) GiB"
fi
echo "Filesystem: $fs_type ($mount_target)"
echo "Free scratch: $((free_bytes / 1000000000)) GB at $BUILD_ROOT"
echo "No source extraction or compilation was performed."
