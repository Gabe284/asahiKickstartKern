# Kernel configuration inputs

Do not treat configs/observed-baseline-options.txt as a complete kernel configuration. Capture the full running configuration from the target system:

    install -D -m 0644 "/boot/config-$(uname -r)" configs/fedora-asahi-7.3.9-400.asahi.fc44.config
    sha256sum configs/fedora-asahi-7.3.9-400.asahi.fc44.config

Before committing it, inspect it for local paths, custom certificates, or other unintended information. A kernel .config is generally suitable for a private project but should still be reviewed.

Hardening changes belong in a minimal, commented fragment and must be reconciled against the Fedora/Asahi config using the kernel's configuration tooling. Do not blindly append duplicate settings or assume every CONFIG symbol is valid for this ARM64 kernel.

## Capturing the complete host baseline

On the Fedora Asahi M1 host, from a clean checkout of this repository:

    bash scripts/capture-kernel-baseline.sh

The script writes the full running kernel config and a small host metadata report into configs/. It requires AArch64, Fedora 44 and 16 KiB pages. It refuses to overwrite an existing capture. Review the new files before committing.

## Hardening candidates

See hardening-candidates.txt. It is a review list, not a directly mergeable config fragment. Every candidate must be verified against the exact Asahi source/Kconfig and tested before being enabled.
