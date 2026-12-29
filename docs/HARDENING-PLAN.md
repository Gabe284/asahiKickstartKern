# Hardening plan

## Baseline first

The running Fedora Asahi 7.3.9 kernel already reports a substantial set of protections enabled. See configs/observed-baseline-options.txt.

The first reproducible build is explicitly an unchanged baseline rebuild. It is a toolchain/packaging validation milestone, not a hardened release.

## Candidate review areas

After capturing the complete .config and auditing the Fedora kernel spec and Asahi patch series, compare candidate settings for:

- module signature enforcement and the actual module signing/trust chain;
- runtime Kernel Lockdown mode and its operational consequences;
- memory initialization on free, where supported and measured;
- ARM64 memory tagging / control-flow features only where supported by the M1 hardware and kernel;
- userfaultfd, perf and other unprivileged attack-surface controls;
- debug and tracing interfaces, while retaining useful diagnostics;
- namespace and BPF controls without breaking containers, networking or observability.

Do not assume all candidate options are available, safe, or performance-neutral on the target kernel. Record every accepted or rejected change with rationale and test evidence.

## Non-goals

- Do not copy a Kicksecure VM configuration onto the host.
- Do not turn off IPv6, WireGuard, SELinux, or required Apple platform drivers merely to reduce attack surface.
- Do not force module signatures before the kernel, initramfs, DKMS/third-party modules, and signing-key enrollment are understood.
- Do not remove existing Fedora kernels or alter the bootloader as part of CI.
