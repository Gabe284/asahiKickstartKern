#!/usr/bin/env bash
# Run as the same unprivileged user that will execute local builds / GitHub Actions.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
PODMAN_ROOT="${PODMAN_ROOT:-$BUILD_ROOT/podman-storage}"
PODMAN_RUNROOT="${PODMAN_RUNROOT:-$BUILD_ROOT/podman-runroot}"
PODMAN_IMAGE="${PODMAN_IMAGE:-docker.io/library/fedora:44}"

"$ROOT/scripts/preflight-builder.sh"

echo "Pulling Fedora 44 ARM64 build container onto dedicated scratch storage..."
podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" pull --arch arm64 "$PODMAN_IMAGE"

echo
echo "BUILDER PREPARATION COMPLETE"
echo "Container image: $PODMAN_IMAGE"
echo "Podman graph root: $PODMAN_ROOT"
echo "The build toolchain and RPM BuildRequires will be installed inside the container, not on the host."
echo "No host DNF transaction, kernel install, bootloader change or compilation was performed."
