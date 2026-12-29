#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/manifests/source.env"

BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
PODMAN_ROOT="${PODMAN_ROOT:-$BUILD_ROOT/podman-storage}"
PODMAN_RUNROOT="${PODMAN_RUNROOT:-$BUILD_ROOT/podman-runroot}"
PODMAN_IMAGE="${PODMAN_IMAGE:-docker.io/library/fedora:44}"
RUN_BUILD="${RUN_BUILD:-NO}"
BUILD_JOBS="${BUILD_JOBS:-1}"

case "$RUN_BUILD" in YES|NO) ;; *) echo "RUN_BUILD must be YES or NO" >&2; exit 2;; esac
[[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "BUILD_JOBS must be a positive integer" >&2; exit 2; }

bash "$ROOT/scripts/preflight-builder.sh"
mkdir -p "$BUILD_ROOT/logs"

if ! podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" image exists "$PODMAN_IMAGE"; then
  podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" pull --arch arm64 "$PODMAN_IMAGE"
fi

log_file="$BUILD_ROOT/logs/container-build-$(date -u +%Y%m%dT%H%M%SZ).log"
echo "Starting Fedora 44 ARM64 container source audit; RUN_BUILD=$RUN_BUILD BUILD_JOBS=$BUILD_JOBS"
echo "Log: $log_file"

set -o pipefail
podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" run --rm --arch arm64 \
  --security-opt label=disable \
  --volume "$BUILD_ROOT:/work:rw" \
  --env COPR_REPO_ID="$COPR_REPO_ID" \
  --env SOURCE_PACKAGE_SPEC="$SOURCE_PACKAGE_SPEC" \
  --env SOURCE_RPM_FILENAME="$SOURCE_RPM_FILENAME" \
  --env SOURCE_RPM_SHA256="$SOURCE_RPM_SHA256" \
  --env SOURCE_NEVRA="$SOURCE_NEVRA" \
  --env RPM_SIGNING_KEY_FINGERPRINT="$RPM_SIGNING_KEY_FINGERPRINT" \
  --env FEDORA_RELEASE="$FEDORA_RELEASE" \
  --env BUILD_JOBS="$BUILD_JOBS" \
  "$PODMAN_IMAGE" /usr/bin/bash -s -- "$RUN_BUILD" \
  < "$ROOT/scripts/container-baseline.sh" 2>&1 | tee "$log_file"

echo "Container task completed. Review $BUILD_ROOT/source-audit/SOURCE-AUDIT.txt before authorizing compilation."
