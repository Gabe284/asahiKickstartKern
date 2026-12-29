# Recovery principles

- Keep the original Fedora Asahi kernels and their initramfs images installed.
- Keep the existing m1n1 → U-Boot → GRUB chain unchanged.
- Do not change the default kernel until a custom kernel has completed a successful one-time boot and hardware smoke test.
- If the custom kernel fails, select the previous Fedora Asahi kernel from GRUB.
- Do not run kernel cleanup commands while validating a new kernel.
- Keep a known-good boot entry available throughout all testing.
