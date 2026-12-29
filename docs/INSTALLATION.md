# Installation plan (not yet authorized for use)

No package produced by the initial baseline workflow is a hardened release. Do not install it as a replacement for the Fedora Asahi kernel.

Before any future custom RPM is installed:

1. Confirm the package NEVRA and module release are unique and do not collide with Fedora packages.
2. Verify RPM signatures and checksums.
3. Inspect package contents, scriptlets, dependency metadata and generated initramfs behavior.
4. Confirm the custom kernel preserves 16 KiB pages and required Asahi drivers/device trees.
5. Install alongside both existing Fedora kernels; never erase the fallback.
6. Confirm the new GRUB entry exists without making it the only or forced default.
7. Test a one-time boot, then verify GPU/display, input, audio, Wi-Fi/network, USB, NVMe, Bluetooth, WireGuard, SELinux, containers and Home Assistant.

Only create a release installation procedure after the RPM spec and build output have been reviewed.
