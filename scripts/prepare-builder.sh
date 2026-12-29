#!/usr/bin/env bash
# Run manually on the dedicated Fedora 44 ARM64 builder, before starting Actions runner.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
SOURCE_DIR="$BUILD_ROOT/source"
mkdir -p "$SOURCE_DIR"

fail() { echo "BUILDER PREPARATION FAILED: $*" >&2; exit 1; }

[[ "$(uname -m)" == "aarch64" ]] || fail "builder architecture must be aarch64"
source /etc/os-release
[[ "${ID:-}" == "fedora" && "${VERSION_ID:-}" == "44" ]] || fail "builder must be Fedora 44"

mount_target="$(findmnt -n -o TARGET --target "$BUILD_ROOT")"
[[ "$mount_target" == "$BUILD_ROOT" ]] || fail "$BUILD_ROOT must be a dedicated mounted filesystem"
fs_type="$(findmnt -n -o FSTYPE --target "$BUILD_ROOT")"
case "$fs_type" in ext4|xfs|btrfs) ;; *) fail "unsupported build filesystem: $fs_type";; esac

if ! dnf5 repolist --enabled | grep -Fq 'group_asahi:kernel'; then
  fail "enable the official Fedora Asahi COPR first: sudo dnf5 copr enable @asahi/kernel"
fi

echo "Installing DNF5/RPM build tooling..."
sudo dnf5 install --assumeyes \
  dnf5-plugins rpm-build rpmdevtools cpio gcc make git findutils xz tar \
  python3 util-linux coreutils

echo "Downloading the pinned Fedora Asahi source RPM..."
dnf5 download --source --destdir "$SOURCE_DIR" "$SOURCE_PACKAGE_SPEC"
SRPM="$SOURCE_DIR/$SOURCE_RPM_FILENAME"
[[ -s "$SRPM" ]] || fail "expected source RPM was not downloaded"

actual_sha="$(sha256sum "$SRPM" | awk '{print $1}')"
[[ "$actual_sha" == "$SOURCE_RPM_SHA256" ]] || \
  fail "source checksum mismatch: expected $SOURCE_RPM_SHA256, got $actual_sha"

echo "Verifying RPM signature..."
signature_output="$(rpmkeys --checksig --verbose "$SRPM" 2>&1)" || {
  printf '%s\n' "$signature_output" >&2
  fail "RPM signature check failed; do not disable GPG checking"
}
printf '%s\n' "$signature_output"
printf '%s\n' "$signature_output" | grep -Fqi "$RPM_SIGNING_KEY_FINGERPRINT" || \
  fail "expected signing-key fingerprint was not shown; independently verify/import the official COPR key"

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || fail "source NEVRA mismatch: $actual_nevra"

echo "Installing source RPM build dependencies. This is the only privileged build-preparation step."
sudo dnf5 builddep --assumeyes "$SRPM"

echo
echo "BUILDER PREPARATION PASSED"
echo "Build root: $BUILD_ROOT"
echo "Source RPM: $SRPM"
echo "SHA-256: $actual_sha"
echo "Next: register the GitHub runner as an unprivileged dedicated user."
