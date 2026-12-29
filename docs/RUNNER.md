# ARM64 Fedora builder and GitHub Actions runner

This workflow builds only on a dedicated Fedora 44 AArch64 machine. GitHub-hosted standard private ARM64 runners provide 2 CPUs, 8 GB RAM and 14 GB SSD, which is not enough scratch capacity for this kernel RPM build.

## Hardware and filesystem

The current supported builder profile enforces:

- Fedora 44, AArch64;
- 4 or more vCPUs;
- at least 14 GiB RAM;
- at least 100,000,000,000 bytes free;
- a separate filesystem mounted exactly at /mnt/asahi-kicksecure-build;
- filesystem type ext4, XFS or Btrfs.

A 150 GB scratch volume is recommended. Put the runner's source/RPM work tree on this filesystem. Do not use the user's M1 internal root partition for the full build.

**Backup storage exclusion:** the user's 1 TB USB SD-card device is exclusively for backups. Never format, repartition, write-test, mount as build storage or repurpose it. The user's internal Apple container, EFI, /boot and RecoveryOS partitions are also out of scope.

## Configure Fedora 44

Enable the official Asahi kernel COPR using DNF5:

    sudo dnf5 install --assumeyes dnf5-plugins
    sudo dnf5 copr enable @asahi/kernel

Ensure GPG checking remains enabled for the COPR repository. Do not bypass a signature or checksum failure.

Mount a separately provisioned build disk at /mnt/asahi-kicksecure-build and assign it to the account that will run preparation and build jobs. Do not guess a block-device path; verify the dedicated volume by model, serial and filesystem UUID before creating or mounting a filesystem.

Clone this repository and run the one-time preparation script as an ordinary user:

    git clone https://github.com/Gabe284/asahiKickstartKern.git
    cd asahiKickstartKern
    bash scripts/prepare-builder.sh

The script downloads the pinned SRPM, checks its SHA-256 and RPM signature/fingerprint, and installs its BuildRequires using sudo. This is a manual setup task, not a workflow step. If the signature fingerprint is unexpected, stop and independently verify the COPR key. Never disable GPG checks.

## Register the self-hosted runner

Use a dedicated, unprivileged OS account (for example, ghrunner). Do not run the GitHub Actions runner as root.

1. In this private repository, open Settings → Actions → Runners → New self-hosted runner.
2. Select Linux and ARM64. GitHub will show commands for the current runner release and a short-lived registration token. Use those current commands; never commit or share the token.
3. Register the runner to this repository with the custom label fedora-44-kernel-builder. GitHub automatically adds the default labels self-hosted, linux and ARM64.
4. Put the runner's work directory on the dedicated scratch disk if practical.
5. Configure and start the runner as a systemd service using the generated svc.sh instructions.

Both validation and build workflows target this same dedicated runner. The validation workflow only runs for pushes to main or manual dispatch; it does not run untrusted pull-request code. The baseline build workflow is manual-only. No secrets or passwordless sudo are needed by CI.

## Validate, then build

Open Actions → Validate repository → Run workflow after registering the runner.

- First, the push-triggered validation job should complete. It checks repository structure and Bash syntax only.
- Next, open Actions → ARM64 baseline build → Run workflow and leave run_build unchecked. The job should pass preflight only.
- Only after preflight is green and builder dependencies have been installed, dispatch it again with run_build checked. This rebuilds the unchanged Fedora Asahi SRPM.

The baseline job uploads only a small inventory/metadata report to GitHub Actions. The RPM files remain on the builder at /mnt/asahi-kicksecure-build/artifacts to avoid consuming the private repository's limited artifact-storage allowance. The packages are not a hardened release and must not be installed.

## Why not the M1 Mac mini as the default builder?

The target Mac has 8 GB RAM and limited free internal storage. The 1 TB removable SD card is reserved for backups. The current build profile therefore requires a larger remote ARM64 builder. A lower-memory native M1 profile could be considered separately if another healthy scratch SSD is available and the build is explicitly capped to a small number of parallel jobs.
