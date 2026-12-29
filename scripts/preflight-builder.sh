#!/usr/bin/env bash
set -euo pipefail

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
MIN_FREE_BYTES="${MIN_FREE_BYTES:-100000000000}"
MIN_RAM_KIB="${MIN_RAM_KIB:-14680064}" # 14 GiB standard; 7 GiB for M1 profile
MIN_AVAILABLE_KIB="${MIN_AVAILABLE_KIB:-524288}" # at least 512 MiB currently available
MIN_CPUS="${MIN_CPUS:-4}"
MIN_SWAP_KIB="${MIN_SWAP_KIB:-0}"
MIN_SWAP_FREE_KIB="${MIN_SWAP_FREE_KIB:-0}"
BACKUP_BY_ID="/dev/disk/by-id/usb-Generic_STORAGE_DEVICE-0:0"

fail() { echo "PREFLIGHT FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "builder architecture must be aarch64"
source /etc/os-release
[[ "${ID:-}" == "fedora" && "${VERSION_ID:-}" == "44" ]] || \
  fail "builder must be Fedora 44 (found ID=${ID:-unknown}, VERSION_ID=${VERSION_ID:-unknown})"

cpus="$(nproc)"
(( cpus >= MIN_CPUS )) || fail "need at least $MIN_CPUS CPUs; found $cpus"

ram_kib="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
(( ram_kib >= MIN_RAM_KIB )) || fail "need at least $((MIN_RAM_KIB / 1024 / 1024)) GiB physical RAM"

available_kib="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)"
(( available_kib >= MIN_AVAILABLE_KIB )) || fail "need at least $((MIN_AVAILABLE_KIB / 1024)) MiB currently available RAM"

if (( MIN_SWAP_KIB > 0 )); then
  swap_total_kib="$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)"
  swap_free_kib="$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)"
  (( swap_total_kib >= MIN_SWAP_KIB )) || fail "need at least $((MIN_SWAP_KIB / 1024 / 1024)) GiB configured swap"
  (( swap_free_kib >= MIN_SWAP_FREE_KIB )) || fail "need at least $((MIN_SWAP_FREE_KIB / 1024 / 1024)) GiB currently free swap"
fi

[[ -d "$BUILD_ROOT" || -d "$(dirname "$BUILD_ROOT")" ]] || fail "BUILD_ROOT parent does not exist"
probe_path="$BUILD_ROOT"
[[ -d "$probe_path" ]] || probe_path="$(dirname "$BUILD_ROOT")"
mount_target="$(findmnt -n -o TARGET --target "$probe_path" 2>/dev/null || true)"
[[ -n "$mount_target" && "$mount_target" != "/" ]] || \
  fail "BUILD_ROOT must reside on a separate mounted filesystem, not the internal OS root filesystem"

fs_type="$(findmnt -n -o FSTYPE --target "$probe_path")"
case "$fs_type" in
  ext4|xfs|btrfs) ;;
  *) fail "unsupported build filesystem '$fs_type'; use ext4, xfs or btrfs" ;;
esac

mount_source="$(findmnt -n -o SOURCE --target "$probe_path")"
source_device="$(readlink -f "${mount_source%%\[*}" 2>/dev/null || true)"
[[ -b "$source_device" ]] || fail "could not resolve build filesystem source to a block device: $mount_source"

root_source="$(findmnt -n -o SOURCE --target /)"
root_device="$(readlink -f "${root_source%%\[*}" 2>/dev/null || true)"
[[ -b "$root_device" ]] || fail "could not resolve root filesystem source: $root_source"

build_ancestry="$(lsblk -s -nrpo NAME "$source_device" | sort -u)"
root_ancestry="$(lsblk -s -nrpo NAME "$root_device" | sort -u)"
if comm -12 <(printf '%s\n' "$build_ancestry") <(printf '%s\n' "$root_ancestry") | grep -q .; then
  fail "build storage and root filesystem share a physical block device; use the separate WD SSD or another disk"
fi

backup_device="$(readlink -f "$BACKUP_BY_ID" 2>/dev/null || true)"
if [[ -n "$backup_device" && -b "$backup_device" ]]; then
  if printf '%s\n' "$build_ancestry" | grep -Fxq "$backup_device"; then
    fail "refusing to use the 1 TB backup-only SD card as build storage"
  fi
fi

mkdir -p "$BUILD_ROOT"
[[ -w "$BUILD_ROOT" ]] || fail "runner account cannot write to $BUILD_ROOT"
free_bytes="$(df -PB1 "$BUILD_ROOT" | awk 'END {print $4}')"
(( free_bytes >= MIN_FREE_BYTES )) || \
  fail "need at least 100 GB free on build storage; found $((free_bytes / 1000000000)) GB"

command -v podman >/dev/null || fail "Podman is required; install it on the host first"
PODMAN_ROOT="${PODMAN_ROOT:-$BUILD_ROOT/podman-storage}"
PODMAN_RUNROOT="${PODMAN_RUNROOT:-$BUILD_ROOT/podman-runroot}"
mkdir -p "$PODMAN_ROOT" "$PODMAN_RUNROOT"

podman_info="$(podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" info --format '{{.Store.GraphRoot}}' 2>&1)" || {
  printf '%s\n' "$podman_info" >&2
  fail "rootless Podman storage initialization failed"
}
case "$podman_info" in
  "$BUILD_ROOT"/*) ;;
  *) fail "Podman graph root is not on the dedicated build filesystem: $podman_info" ;;
esac

echo "PREFLIGHT PASSED"
echo "Architecture: $(uname -m)"
echo "Fedora: ${VERSION_ID}"
echo "CPUs: $cpus"
echo "RAM: $((ram_kib / 1024 / 1024)) GiB; available: $((available_kib / 1024)) MiB"
if (( MIN_SWAP_KIB > 0 )); then
  echo "Swap total/free: $((swap_total_kib / 1024 / 1024))/$((swap_free_kib / 1024 / 1024)) GiB"
fi
echo "Build filesystem: $fs_type ($mount_source mounted at $mount_target)"
echo "Free scratch: $((free_bytes / 1000000000)) GB"
echo "Podman graph root: $podman_info"
echo "Backup-only SD card: excluded by stable device ID and physical-device ancestry"
echo "No kernel compilation or host package installation was performed."
