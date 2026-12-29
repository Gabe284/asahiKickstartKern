# Asahi Kicksecure Kernel

Private project scaffold for a hardened Fedora Asahi kernel on Apple M1-class ARM64 systems.

> **Status: scaffold / baseline validation only.** This repository does not yet contain a reviewed hardening patch set, a complete captured running-kernel configuration, or a release-ready custom kernel. The first build workflow is deliberately manual and defaults to preflight-only. It can optionally rebuild the *unchanged* Fedora Asahi source RPM as a baseline reproducibility test. That baseline is not the hardened kernel.

## Target platform

- Fedora Asahi Remix 44
- Apple M1 Mac mini (aarch64)
- 16 KiB kernel pages (CONFIG_ARM64_16K_PAGES=y)
- Fedora Asahi kernel source: 7.3.9-400.asahi.fc44
- Source package: kernel-7.3.9-400.asahi.fc44.src.rpm
- Expected source RPM SHA-256: e5e64c84c80ae0471ae43b6af22910e13e6c96df38832a97418e31b3895ac1b6

The source RPM is intentionally not committed to Git. It is 163 MiB and is retrieved by the build runner from the configured Fedora Asahi COPR repository. The downloaded SRPM is checked against the recorded checksum and RPM signature before use.

## Safety boundaries

- Never repartition, format, test-write, or repurpose the user's 1 TB SD-card backup device.
- Do not resize the Apple container, Fedora partition, EFI partition, /boot, or RecoveryOS partition as part of this project.
- Keep stock Fedora Asahi kernels installed and bootable.
- Do not modify m1n1, U-Boot, GRUB, or the active boot entry as part of CI.
- Do not force module signatures until the signing key, module trust chain, and out-of-tree module compatibility are reviewed.
- Do not disable IPv6, WireGuard, BPF globally, user namespaces, container features, or Apple DART/IOMMU functionality merely to imitate a VM-oriented hardening profile.
- Never publish or install a kernel RPM from an unreviewed pull request.

## Repository layout

- .github/workflows/: CI validation and manual ARM64 baseline build
- configs/: captured baseline and reviewed hardening fragments
- patches/: reviewed, documented patch series only
- manifests/: immutable source package identity and checksum
- scripts/: source verification, runner preflight and build helpers
- docs/: build, hardening, install and recovery procedures

## First-time setup

This project is hosted in the private repository Gabe284/asahiKickstartKern.

1. Review docs/RUNNER.md before registering any self-hosted runner.
2. Enable the Validate repository Actions workflow. It runs on ordinary GitHub-hosted Ubuntu and does not compile a kernel.
3. Configure a disposable Fedora 44 AArch64 builder with the requirements in docs/RUNNER.md.
4. Run ARM64 baseline build (manual) with confirm_baseline_build=false first. This performs preflight only.
5. Only after preflight succeeds, manually dispatch it again with confirm_baseline_build=true to rebuild the unmodified SRPM. That test may consume substantial CPU, RAM, disk and package downloads.

## Source provenance

See manifests/source.env and docs/SOURCE.md. The SHA-256 and RPM signing-key fingerprint were reported by the user's Fedora machine. The key fingerprint must still be compared against an independently obtained official COPR public key before a release is trusted.

## Current hardening baseline

The running kernel already reported these options enabled:

- CONFIG_ARM64_16K_PAGES
- CONFIG_RANDOMIZE_BASE
- CONFIG_STACKPROTECTOR_STRONG
- CONFIG_BPF_UNPRIV_DEFAULT_OFF
- CONFIG_MODULE_SIG and CONFIG_MODULE_SIG_ALL
- CONFIG_SECURITY_SELINUX
- CONFIG_INIT_ON_ALLOC_DEFAULT_ON
- CONFIG_FORTIFY_SOURCE
- CONFIG_HARDENED_USERCOPY
- CONFIG_ARM64_PTR_AUTH and CONFIG_ARM64_PTR_AUTH_KERNEL
- CONFIG_STRICT_KERNEL_RWX and CONFIG_STRICT_MODULE_RWX
- CONFIG_SLAB_FREELIST_RANDOM and CONFIG_SLAB_FREELIST_HARDENED
- CONFIG_SECURITY_YAMA, CONFIG_SECURITY_LOCKDOWN_LSM, CONFIG_SECURITY_LANDLOCK
- CONFIG_DEBUG_WX and CONFIG_KFENCE

This list is an observation, not a full .config. The actual /boot/config-$(uname -r) must be captured into configs/ and reviewed before any hardening delta is chosen. CONFIG_MODULE_SIG_ALL=y does not, by itself, mean signature enforcement is enabled at module-load time. Kernel Lockdown was compiled in, but the reported runtime mode was none.

## Licensing

The upstream Linux kernel is GPL-2.0-only. Fedora packaging, Asahi patches, third-party patches, scripts and documentation may have distinct licensing terms. Add per-file or directory licensing notices only after reviewing the provenance of material copied into this repository. Do not imply that all upstream kernel source is relicensed by this project.
