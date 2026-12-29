# Hardening plan

## Baseline first

The running Fedora Asahi 7.3.9 kernel already reports a substantial set of protections enabled. See configs/observed-baseline-options.txt. A complete captured config is required before selecting any new option; use scripts/capture-kernel-baseline.sh on the M1 host.

The first reproducible build is explicitly an unchanged baseline rebuild. It is a toolchain/packaging validation milestone, not a hardened release.

## Kicksecure compatibility boundary

Kicksecure's hardened-kernel project documents separate host and VM configurations. It is marked developer-only, has incomplete documentation, and its additional linux-hardened patch series targets LTS kernels. The M1 system is a hardware host running Fedora Asahi 7.3.9, not a generic Debian VM. Therefore:

- Use Kicksecure's host-hardening approach as a reference, not its VM configuration.
- Do not apply the linux-hardened patch set to the 7.3.9 Asahi source without a clean application and full review.
- Retain the Fedora Asahi platform sources, config, module packaging and boot integration.
- Evaluate the upstream Linux hardening Kconfig fragment as a candidate list, but reconcile each symbol against the exact 7.3.9 Kconfig and ARM64 hardware.

References:
- Kicksecure hardened-kernel project: https://github.com/Kicksecure/hardened-kernel
- Kicksecure hardened-kernel documentation: https://www.kicksecure.com/wiki/Hardened-kernel
- Upstream Linux hardening Kconfig fragment: https://github.com/torvalds/linux/blob/master/kernel/configs/hardening.config
- Kernel Self Protection Project recommendations: https://kspp.github.io/Recommended_Settings

## Candidate review areas

See configs/hardening-candidates.txt. After capturing the complete .config and auditing the Fedora kernel spec and Asahi patch ordering, compare candidate settings for:

- memory initialization on free and stack initialization;
- kernel stack erasure and linked-list integrity checks;
- module signature enforcement and the actual module signing/trust chain;
- runtime Kernel Lockdown mode and its operational consequences;
- ARM64 memory tagging / control-flow features only where supported by the M1 hardware, compiler and kernel;
- userfaultfd, perf and other unprivileged attack-surface controls;
- debug and tracing interfaces, while retaining useful diagnostics;
- namespace and BPF controls without breaking containers, networking or observability.

Do not assume any candidate is available, safe, or performance-neutral on the target kernel. Record each accepted or rejected change with rationale and test evidence.

## Non-goals

- Do not copy a Kicksecure VM configuration onto the host.
- Do not turn off IPv6, WireGuard, SELinux, or required Apple platform drivers merely to reduce attack surface.
- Do not force module signatures before the kernel, initramfs, DKMS/third-party modules, and signing-key enrollment are understood.
- Do not remove existing Fedora kernels or alter the bootloader as part of CI.
