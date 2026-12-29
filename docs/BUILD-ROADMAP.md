# Build roadmap and acceptance gates

## Gate 0 — Repository integrity

- [x] Private repository initialized.
- [x] Source SRPM identity and SHA-256 recorded.
- [x] Build inputs and safety boundaries documented.
- [ ] Static GitHub Actions validation green (the current job is queued awaiting a matching self-hosted runner).

## Gate 1 — Builder readiness

- [ ] Verified separate scratch SSD available; native M1 Fedora 44 Podman builder provisioned (remote ARM64 remains an alternative).
- [ ] Dedicated ext4/XFS/Btrfs scratch filesystem mounted at /mnt/asahi-kicksecure-build.
- [ ] Source signature and fingerprint independently verified.
- [ ] RPM BuildRequires installed.
- [ ] Repository-level self-hosted runner online with fedora-44-kernel-builder label.
- [ ] Manual preflight-only workflow green.

## Gate 2 — Baseline reproducibility

- [ ] Unchanged Fedora Asahi 7.3.9-400.asahi.fc44 SRPM rebuilt successfully.
- [ ] Build logs retained.
- [ ] RPM contents, NEVRA, module release and 16 KiB page configuration inspected.
- [ ] No installation performed.

## Gate 3 — Real hardened kernel

- [ ] Run scripts/capture-kernel-baseline.sh, review the full /boot/config capture and commit it.
- [ ] Run scripts/inspect-srpm-local.sh and inspect kernel.spec and Fedora/Asahi patch ordering.
- [ ] Compare complete base configuration with actual packaged config.
- [ ] Select only supported hardening deltas; record rationale and expected trade-offs.
- [ ] Build custom RPMs with unique release/package identity; verify modules and initramfs packaging.
- [ ] Check symbols, config, signatures, ABI/package naming and installed files.
- [ ] Rebuild from a clean runner and compare build inputs/manifests.

## Gate 4 — Hardware validation and release

- [ ] Preserve original Fedora 7.3.9 and 7.3.4 kernels and recovery images.
- [ ] Inspect package scriptlets and generated boot entries.
- [ ] Test one-time boot only, with stock kernel selected as recovery.
- [ ] Validate M1 SoC, DART/IOMMU, GPU/display, Wi-Fi/network, Bluetooth, USB, NVMe, audio, suspend/resume, WireGuard, SELinux, containers and Home Assistant.
- [ ] Assess performance and memory overhead.
- [ ] Sign release artifacts outside untrusted CI, publish checksums/SBOM/build metadata.
- [ ] Document rollback and only then consider changing default kernel.
