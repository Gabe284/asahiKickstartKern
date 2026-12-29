# ARM64 Fedora builder and GitHub Actions runner

The workflows build only on a dedicated Fedora 44 AArch64 machine. Standard private GitHub-hosted ARM64 runners are too small for this kernel RPM build.

## Common storage requirement

Both profiles require:

- Fedora 44, AArch64;
- a separate filesystem mounted exactly at /mnt/asahi-kicksecure-build;
- filesystem type ext4, XFS or Btrfs;
- at least 100,000,000,000 bytes free (100 GB);
- the runner account owns or can write to the mount.

A 150 GB or larger scratch volume is recommended. The runner's source/RPM tree must stay on this volume, not on the Mac mini's internal root filesystem.

**Backup storage exclusion:** the user's 1 TB USB SD-card device is exclusively for backups. Never format, repartition, write-test, mount as build storage or repurpose it. Do not resize the Apple container, Fedora partition, EFI, /boot or RecoveryOS partitions either.

## Builder profiles

### standard

For a remote or dedicated ARM64 builder:

- at least 4 vCPUs;
- at least 14 GiB physical RAM;
- 4 build jobs.

### m1-lowram (experimental)

For the user's native M1 Mac mini only, and only if a separate healthy scratch SSD is available:

- at least 2 CPUs;
- at least 7 GiB physical RAM;
- at least 8 GiB configured swap, with at least 4 GiB free swap at preflight;
- at least 100 GB free on the separate build filesystem;
- kernel RPM compilation throttled to one parallel job.

This profile is deliberately slow and is not a guarantee that the Fedora kernel spec will never hit memory pressure. The M1 Mac's 8 GB RAM and swap may still be insufficient for some debug/link stages. Stop if the system begins thrashing or reports OOM errors; do not increase parallelism to work around it. The M1 profile does not authorize using the 1 TB backup SD card.

## Configure Fedora 44

Enable the official Asahi kernel COPR using DNF5:

    sudo dnf5 install --assumeyes dnf5-plugins
    sudo dnf5 copr enable @asahi/kernel

Leave GPG checking enabled. The builder preparation script locates the gpgkey configured for the exact COPR repo, verifies its fingerprint against the pinned expected fingerprint, imports that public key, downloads the source RPM, verifies SHA-256/signature/NEVRA and installs the source RPM BuildRequires.

Do not guess a block-device path or format a disk. Run `bash scripts/inspect-storage-readonly.sh` to inventory `/dev/sda` and `/dev/sdb` without writing to them. Verify any dedicated scratch SSD by model, serial, filesystem UUID, mountpoint and health before preparing it. `/dev/sdb` is the 1 TB backup-only card and is excluded regardless of its free space.

Create a dedicated unprivileged OS account for the Actions runner. It must NOT be a member of wheel and must NOT have sudo rights:

    sudo useradd --create-home --shell /bin/bash ghrunner

Check out this private repository as your normal administrative account, then run the preparation script from that checkout:

    git clone https://github.com/Gabe284/asahiKickstartKern.git
    cd asahiKickstartKern
    BUILD_USER=ghrunner bash scripts/prepare-builder.sh

The script uses your administrator's sudo rights only for system package/key preparation. It then assigns the dedicated build mount root, source RPM directory and DNF cache to ghrunner. It does not recursively change ownership of unrelated files on the build volume. The GitHub Actions service runs as ghrunner without sudo rights.

The scratch filesystem must already be mounted at /mnt/asahi-kicksecure-build before running this. The script uses that volume for DNF cache and source RPM files, but Fedora BuildRequires still install into the operating system. Review the DNF transaction and ensure the builder's OS root has sufficient free space before accepting dependency installation.

The manual source-audit step runs before any baseline compilation in the workflow. It extracts only the spec, patch changelog and 16 KB configuration from the verified SRPM. Review the generated SOURCE-AUDIT.txt and preprocessed spec before enabling the baseline compilation.

This manual setup uses sudo for package installation, RPM key import and BuildRequires. The GitHub Actions runner itself runs unprivileged and does not have passwordless sudo.

## Register the self-hosted runner

Use a dedicated, unprivileged OS account (for example, ghrunner). Do not run the GitHub Actions runner as root.

1. Open this private repository's Settings → Actions → Runners → New self-hosted runner.
2. Select Linux and ARM64. Use the current commands and short-lived registration token shown by GitHub; never commit or share the token.
3. Add the custom label fedora-44-kernel-builder. GitHub also adds self-hosted, linux and ARM64.
4. Put the runner work directory on the dedicated scratch volume where practical.
5. Configure and start the runner as a systemd service using the generated svc.sh instructions.

Both workflows target this private runner. Validation runs only on pushes to main or manual dispatch; it does not execute untrusted pull-request code. The baseline build is manual-only.

## Validate, then build

1. After registering the runner, confirm the push-triggered Validate repository workflow passes.
2. Open Actions → ARM64 baseline build → Run workflow.
3. First run with run_build unchecked. Confirm preflight passes.
4. Then run with run_build checked and select the appropriate builder_profile.

The m1-lowram profile should be selected only after the separate scratch SSD is proven healthy and mounted at /mnt/asahi-kicksecure-build. The standard profile requires the larger memory/CPU allocation.

The baseline workflow uploads only a small inventory/metadata report. RPM files remain on the builder at /mnt/asahi-kicksecure-build/artifacts. This baseline is not a hardened release and must not be installed.
