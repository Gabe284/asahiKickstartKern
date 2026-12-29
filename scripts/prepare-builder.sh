#!/usr/bin/env bash
# Run manually on the dedicated Fedora 44 ARM64 builder, before starting Actions runner.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
BUILD_USER="${BUILD_USER:-ghrunner}"
SOURCE_DIR="$BUILD_ROOT/source"
mkdir -p "$SOURCE_DIR" "$BUILD_ROOT/dnf-cache"
id "$BUILD_USER" >/dev/null 2>&1 || {
  echo "BUILDER PREPARATION FAILED: runner account '$BUILD_USER' does not exist" >&2
  exit 1
}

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
sudo dnf5 --setopt=cachedir="$BUILD_ROOT/dnf-cache" install --assumeyes \
  dnf5-plugins rpm-build rpmdevtools cpio gcc make git findutils xz tar \
  python3 util-linux coreutils gnupg2 curl

echo "Locating the GPG key configured for the exact @asahi/kernel repository..."
repo_file="$(grep -RlF "[$COPR_REPO_ID]" /etc/yum.repos.d /etc/dnf/repos.d 2>/dev/null | head -n 1 || true)"
[[ -n "$repo_file" ]] || fail "could not find the enabled @asahi/kernel repository file"

gpgkey_ref="$(awk -v section="[$COPR_REPO_ID]" '
  /^\[/ { inrepo = ($0 == section); next }
  inrepo && /^gpgkey=/ { sub(/^gpgkey=/, ""); print; exit }
' "$repo_file")"
[[ -n "$gpgkey_ref" ]] || fail "the @asahi/kernel repository has no gpgkey setting"

case "$gpgkey_ref" in
  file://*)
    key_file="${gpgkey_ref#file://}"
    ;;
  https://*)
    key_file="$BUILD_ROOT/asahi-kernel-copr-pubkey.gpg"
    curl --fail --location --silent --show-error "$gpgkey_ref" --output "$key_file"
    ;;
  *)
    fail "unsupported COPR gpgkey reference: $gpgkey_ref"
    ;;
esac

[[ -r "$key_file" ]] || fail "COPR public key file is not readable: $key_file"
actual_fingerprint="$(gpg --batch --show-keys --with-colons "$key_file" | awk -F: '$1 == "fpr" { print toupper($10); exit }')"
expected_fingerprint="$(printf '%s' "$RPM_SIGNING_KEY_FINGERPRINT" | tr '[:lower:]' '[:upper:]')"
[[ "$actual_fingerprint" == "$expected_fingerprint" ]] || \
  fail "COPR signing-key fingerprint mismatch: expected $expected_fingerprint, got ${actual_fingerprint:-none}"

echo "Verified COPR key fingerprint: $actual_fingerprint"
sudo rpmkeys --import "$key_file"

echo "Downloading the pinned Fedora Asahi source RPM..."
dnf5 --setopt=cachedir="$BUILD_ROOT/dnf-cache" download --source --destdir "$SOURCE_DIR" "$SOURCE_PACKAGE_SPEC"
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
  fail "expected signing-key fingerprint was not shown by rpmkeys"

actual_nevra="$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}' "$SRPM")"
[[ "$actual_nevra" == "$SOURCE_NEVRA" ]] || fail "source NEVRA mismatch: $actual_nevra"

echo "Installing source RPM build dependencies. This is the only privileged build-preparation step."
sudo dnf5 --setopt=cachedir="$BUILD_ROOT/dnf-cache" builddep --assumeyes "$SRPM"

# CI runs as a dedicated unprivileged account with no sudo rights. Only the
# dedicated build mount root and the directories created by this script are
# reassigned; this does not recursively change unrelated files on the volume.
sudo chown "$BUILD_USER:$BUILD_USER" "$BUILD_ROOT"
sudo chown -R "$BUILD_USER:$BUILD_USER" "$SOURCE_DIR" "$BUILD_ROOT/dnf-cache"

echo
echo "BUILDER PREPARATION PASSED"
echo "Build root: $BUILD_ROOT"
echo "Source RPM: $SRPM"
echo "SHA-256: $actual_sha"
echo "COPR key fingerprint: $actual_fingerprint"
echo "Build mount ownership prepared for: $BUILD_USER"
echo "Register the GitHub runner as '$BUILD_USER'; do not grant this account sudo rights."
