#!/usr/bin/env bash
# Run as the same unprivileged user that will execute local builds / GitHub Actions.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ROOT="${BUILD_ROOT:-/mnt/asahi-kicksecure-build}"
PODMAN_ROOT="${PODMAN_ROOT:-$BUILD_ROOT/podman-storage}"
PODMAN_RUNROOT="${PODMAN_RUNROOT:-$BUILD_ROOT/podman-runroot}"
PODMAN_IMAGE="${PODMAN_IMAGE:-docker.io/library/fedora:44}"

# Defaults match the 8 GB M1 Mac mini profile. Override MIN_* for a larger builder.
export MIN_CPUS="${MIN_CPUS:-2}"
export MIN_RAM_KIB="${MIN_RAM_KIB:-7340032}"
export MIN_SWAP_KIB="${MIN_SWAP_KIB:-8388608}"
export MIN_SWAP_FREE_KIB="${MIN_SWAP_FREE_KIB:-4194304}"
export MIN_AVAILABLE_KIB="${MIN_AVAILABLE_KIB:-524288}"

bash "$ROOT/scripts/preflight-builder.sh"

echo "Pulling Fedora 44 ARM64 build container onto dedicated scratch storage..."
podman --root "$PODMAN_ROOT" --runroot "$PODMAN_RUNROOT" pull --arch arm64 "$PODMAN_IMAGE"

echo
echo "BUILDER PREPARATION COMPLETE"
echo "Container image: $PODMAN_IMAGE"
echo "Podman graph root: $PODMAN_ROOT"
echo "The compiler, RPM BuildRequires and source archive will stay inside/on the build container and scratch disk."
echo "No host DNF transaction, kernel install, bootloader change or compilation was performed."
