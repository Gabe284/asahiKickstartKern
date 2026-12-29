#!/usr/bin/env bash
set -euo pipefail

BUILD_ROOT="${BUILD_ROOT:-${RUNNER_TEMP:-/var/tmp}/asahi-kicksecure}"
MIN_FREE_BYTES="${MIN_FREE_BYTES:-100000000000}"
MIN_RAM_KIB="${MIN_RAM_KIB:-14680064}" # 14 GiB
MIN_CPUS="${MIN_CPUS:-4}"

fail() { echo "PREFLIGHT FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "runner architecture must be aarch64"

source /etc/os-release
[[ "${ID:-}" == "fedora" && "${VERSION_ID:-}" == "44" ]] || \
  fail "runner must be Fedora 44 (found ID=${ID:-unknown}, VERSION_ID=${VERSION_ID:-unknown})"

cpus="$(nproc)"
(( cpus >= MIN_CPUS )) || fail "need at least ${MIN_CPUS} CPUs; found ${cpus}"

ram_kib="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
(( ram_kib >= MIN_RAM_KIB )) || fail "need at least 14 GiB RAM; found $((ram_kib / 1024 / 1024)) GiB"

mkdir -p "$BUILD_ROOT"
free_bytes="$(df -PB1 "$BUILD_ROOT" | awk 'END {print $4}')"
(( free_bytes >= MIN_FREE_BYTES )) || fail "need at least 100 GB free at $BUILD_ROOT; found $((free_bytes / 1000000000)) GB"

for command_name in dnf5 rpmbuild rpmkeys rpmdev-setuptree cpio sha256sum; do
  command -v "$command_name" >/dev/null || fail "required command missing: $command_name"
done

dnf5 download --help >/dev/null 2>&1 || fail "DNF5 download plugin is unavailable"
dnf5 builddep --help >/dev/null 2>&1 || fail "DNF5 builddep plugin is unavailable"
dnf5 repolist --enabled | grep -Fq 'group_asahi:kernel' || \
  fail "the enabled @asahi/kernel COPR repository was not found"
sudo -n true >/dev/null 2>&1 || fail "runner user needs non-interactive sudo for build dependency installation"

echo "PREFLIGHT PASSED"
echo "Architecture: $(uname -m)"
echo "Fedora: ${VERSION_ID}"
echo "CPUs: $cpus"
echo "RAM: $((ram_kib / 1024 / 1024)) GiB"
echo "Free scratch: $((free_bytes / 1000000000)) GB at $BUILD_ROOT"
echo "No source extraction or compilation was performed."
