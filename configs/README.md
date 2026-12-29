# Kernel configuration inputs

Do not treat configs/observed-baseline-options.txt as a complete kernel configuration. Capture the full running configuration from the target system:

    install -D -m 0644 "/boot/config-$(uname -r)" configs/fedora-asahi-7.3.9-400.asahi.fc44.config
    sha256sum configs/fedora-asahi-7.3.9-400.asahi.fc44.config

Before committing it, inspect it for local paths, custom certificates, or other unintended information. A kernel .config is generally suitable for a private project but should still be reviewed.

Hardening changes belong in a minimal, commented fragment and must be reconciled against the Fedora/Asahi config using the kernel's configuration tooling. Do not blindly append duplicate settings or assume every CONFIG symbol is valid for this ARM64 kernel.
