# Asahi Kicksecure Kernel

Public project to build and validate a hardened Fedora Asahi kernel for Apple M1-class ARM64 systems.

> **Status: scaffold and builder preparation.** No custom hardened kernel has been compiled or released. The current baseline job is explicitly an unchanged Fedora Asahi source RPM rebuild for packaging/toolchain validation. It is not a hardened release.

## Target platform

- Fedora Asahi Remix 44
- Apple M1 Mac mini (aarch64)
- 16 KiB kernel pages (CONFIG_ARM64_16K_PAGES=y)
- Fedora Asahi kernel source: 7.3.9-400.asahi.fc44
- Source package: kernel-7.3.9-400.asahi.fc44.src.rpm
- Expected source RPM SHA-256: e5e64c84c80ae0471ae43b6af22910e13e6c96df38832a97418e31b3895ac1b6

The source RPM is not committed to Git. The builder retrieves it from the enabled Fedora Asahi COPR and validates the hash and RPM signature before use.

## Safety boundaries

- The user's 1 TB USB SD-card device is reserved exclusively for backups. Never format, repartition, write-test, mount as build storage or repurpose it.
- Do not resize the Apple container, Fedora partition, EFI partition, /boot or RecoveryOS partition.
- Keep Fedora's stock kernels installed and bootable.
- Do not change m1n1, U-Boot, GRUB or the active boot entry in CI.
- Do not force module signatures until the signing/trust chain and third-party module compatibility are reviewed.
- Do not disable IPv6, WireGuard, SELinux, BPF globally, containers or Apple DART/IOMMU functionality merely to imitate a VM hardening profile.
- Never install or publish an RPM from an unreviewed source or pull request.

## Repository layout

- .github/workflows/: self-hosted validation and manual ARM64 baseline build
- configs/: captured baseline and reviewed hardening fragments
- patches/: documented patch series only
- manifests/: immutable source package identity and checksum
- scripts/: source verification, builder preparation and build helpers
- docs/: build, hardening, runner, installation and recovery procedures

## Builder setup

Before provisioning scratch storage, run the small local source-spec audit (it extracts only three small files from the already-downloaded SRPM):

    bash scripts/inspect-srpm-local.sh

Review `~/asahi-kicksecure/inspect-local/SOURCE-AUDIT.txt`. Then see docs/RUNNER.md for the external SSD and containerized build process.

See docs/RUNNER.md. The recommended first builder is the M1 itself using rootless Podman with the Fedora 44 AArch64 container image. Its kernel toolchain, BuildRequires, source and build tree reside on a separate ext4/XFS/Btrfs scratch filesystem, not the Mac's internal root filesystem. The 1 TB SD card is backup-only and excluded.

After verifying a separate scratch disk and mounting it, use `BUILD_ROOT=/path/on/the/verified/SSD bash scripts/prepare-builder.sh`. Then run `BUILD_ROOT=/path/on/the/verified/SSD bash scripts/run-local-baseline.sh` for source audit only. Compilation requires a separate explicit opt-in: `CONFIRM_BASELINE_BUILD=YES BUILD_ROOT=/path/on/the/verified/SSD bash scripts/run-local-baseline.sh`. This compiles the unchanged baseline, not the hardened kernel. The host's DNF packages and root filesystem are not used for kernel BuildRequires.

Both validation and baseline-build workflows target the dedicated self-hosted runner. The scratch SSD also retains Podman image layers, DNF metadata/downloads and the verified source RPM between runs; ccache is intentionally deferred until the exact kernel.spec compiler integration is validated. The baseline build is manual-only. No pull-request workflow is allowed to execute on this self-hosted runner.

## Current hardening baseline

The user's running kernel already reported these protections enabled:

- CONFIG_ARM64_16K_PAGES, CONFIG_RANDOMIZE_BASE, CONFIG_STACKPROTECTOR_STRONG
- CONFIG_BPF_UNPRIV_DEFAULT_OFF, CONFIG_MODULE_SIG, CONFIG_MODULE_SIG_ALL
- CONFIG_SECURITY_SELINUX, CONFIG_INIT_ON_ALLOC_DEFAULT_ON, CONFIG_FORTIFY_SOURCE
- CONFIG_HARDENED_USERCOPY, CONFIG_ARM64_PTR_AUTH, CONFIG_ARM64_PTR_AUTH_KERNEL
- CONFIG_STRICT_KERNEL_RWX, CONFIG_STRICT_MODULE_RWX
- CONFIG_SLAB_FREELIST_RANDOM, CONFIG_SLAB_FREELIST_HARDENED
- CONFIG_SECURITY_YAMA, CONFIG_SECURITY_LOCKDOWN_LSM, CONFIG_SECURITY_LANDLOCK
- CONFIG_DEBUG_WX, CONFIG_KFENCE

This is an observed subset, not a complete .config. Capture and review the exact installed config before proposing changes. CONFIG_MODULE_SIG_ALL=y does not itself enforce signatures at load time. Lockdown support was compiled in, but the reported active mode was none.

## Licensing

Linux kernel source is GPL-2.0-only. Fedora packaging, Asahi patches, third-party patches and scripts may carry separate licensing terms. Review provenance before copying material and add accurate notices; do not imply that all upstream source has been relicensed by this project.
