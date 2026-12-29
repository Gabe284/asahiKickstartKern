# ARM64 Fedora builder and GitHub Actions runner

This workflow builds only on a dedicated Fedora 44 AArch64 machine. GitHub-hosted standard private ARM64 runners are insufficient for this baseline kernel build: GitHub lists 2 CPUs, 8 GB RAM and 14 GB SSD for standard ARM64 runners. The target kernel build needs materially more scratch space.

## Hardware and filesystem

Minimum enforced by preflight:

- Fedora 44, AArch64;
- 4 or more vCPUs;
- at least 14 GiB RAM;
- at least 100,000,000,000 bytes free;
- a separate filesystem mounted exactly at /mnt/asahi-kicksecure-build;
- filesystem type ext4, XFS or Btrfs.

A 150 GB scratch volume is recommended. Put the runner's source/RPM work tree on this filesystem. Do not use the user's M1 internal root partition for the full build.

**Backup storage exclusion:** the user's 1 TB USB SD-card device is exclusively for backups. Never format, repartition, write-test, mount as build storage, or otherwise repurpose it. The user's internal Apple container, EFI, /boot and RecoveryOS partitions are also out of scope.

## Configure Fedora 44

Enable the official Asahi kernel COPR using DNF5:

    sudo dnf5 install --assumeyes dnf5-plugins
    sudo dnf5 copr enable @asahi/kernel

Ensure GPG checking remains enabled for the COPR repository. Do not bypass a signature or checksum failure.

Mount a separately provisioned build disk at /mnt/asahi-kicksecure-build and assign it to the account that will run preparation and build jobs. Do not guess a block-device path; verify the dedicated volume by model, serial, and filesystem UUID before creating or mounting a filesystem.

Clone this repository and run the one-time preparation script as an ordinary user:

    git clone https://github.com/Gabe284/asahiKickstartKern.git
    cd asahiKickstartKern
    bash scripts/prepare-builder.sh

The script downloads the pinned SRPM, checks its SHA-256 and RPM signature/fingerprint, and installs its RPM BuildRequires using sudo. This is a manual setup task, not a workflow step. If the signature fingerprint is unexpected, stop and independently verify the COPR key. Never disable GPG checks.

## Register the self-hosted runner

Use a dedicated, unprivileged OS account (for example, ghrunner). Do not run the GitHub Actions runner as root.

1. In this private repository, open Settings → Actions → Runners → New self-hosted runner.
2. Select Linux and ARM64. GitHub will show commands for the current runner release and a short-lived registration token. Use those current commands; never commit or share the token.
3. Register the runner to this repository with the custom label fedora-44-kernel-builder. The workflow also requires the standard labels self-hosted, linux and ARM64.
4. Set the runner work directory to a location on the dedicated scratch disk if practical.
5. Configure and start the runner as a systemd service using the runner's generated svc.sh instructions. GitHub documents svc.sh install/start for Linux systemd hosts.

The runner is dedicated to this private repository. Do not use it for untrusted pull-request jobs or unrelated workloads. The build workflow is manual-only and no secrets are required.

## Validate, then build

Open Actions → ARM64 baseline build → Run workflow.

- First run: leave run_build unchecked. The job should pass preflight only.
- Second run: select run_build only after preflight is green and the builder dependencies have been installed. This compiles the unchanged Fedora Asahi SRPM and uploads a short-lived artifact.

This baseline build is not hardened and must not be installed as the finished project kernel. It is a reproducibility/packaging milestone.

## Why not the M1 Mac mini as the runner?

The target Mac has 8 GB RAM and only a small amount of free internal storage. The 1 TB removable SD card is reserved for backups. It therefore does not meet the preflight requirements and must not be made to run this build.
