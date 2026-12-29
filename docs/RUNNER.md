# Native M1 and remote ARM64 builder setup

The preferred first build is native AArch64 on the user's Fedora Asahi M1 Mac mini, using rootless Podman and the Fedora 44 container image. This keeps the host's RPM BuildRequires and compiler environment out of the nearly-full internal Fedora root filesystem.

## Strict storage exclusions

- The 1 TB USB SD-card device with stable ID `usb-Generic_STORAGE_DEVICE-0:0` is for backups only. Never format, repartition, write-test, mount as build storage, or repurpose it.
- Do not resize the Apple internal container, Fedora partition, EFI, /boot or RecoveryOS partitions.
- Do not use the internal root filesystem as build storage.
- Use a separate, verified SSD with ext4, XFS or Btrfs and at least 100 GB free. The observed 500 GB WD SSD is only a candidate until its identity, filesystem, UUID, SMART health and current contents are inspected.

## 0. Audit the already-downloaded SRPM without the external SSD

The user's 163 MiB SRPM is already at `~/asahi-kicksecure/source/`. The following inspection extracts only three small files and does not compile:

    bash scripts/inspect-srpm-local.sh

It writes `~/asahi-kicksecure/inspect-local/SOURCE-AUDIT.txt`. Capture the complete running host config separately:

    bash scripts/capture-kernel-baseline.sh

The config capture writes two small files into this repository's `configs/` directory and refuses to overwrite a previous capture. Review the result before committing it. These two steps can be done before the WD drive is ready.

## 1. Inspect the candidate SSD without writing

Update the repository and run the read-only inspection helper:

    cd ~/asahiKickstartKern
    git pull --ff-only
    bash scripts/inspect-storage-readonly.sh

The helper inventories /dev/sda only. It does not mount, fsck, format, repartition or write-test it. The backup SD card is not queried by the detailed device-inspection loop.

Review the model, serial, transport, partition table, filesystem, mountpoint, SMART data and recent I/O errors. Do not use the WD SSD if it shows I/O errors, disconnects or failing health indicators. Do not assume /dev/sda will remain the same device name.

## 2. Mount an existing suitable Linux filesystem without formatting

If the WD SSD already contains a healthy ext4/XFS/Btrfs filesystem with sufficient free space, it can be mounted without reformatting. Use its verified filesystem UUID; do not guess the device path.

Example after verifying the UUID and existing filesystem:

    sudo mkdir -p /mnt/wd-build-ssd
    sudo mount UUID=<verified-filesystem-uuid> /mnt/wd-build-ssd
    mkdir -p /mnt/wd-build-ssd/asahi-kicksecure-build

Do not run mkfs, parted, fdisk, wipefs, f3write, fsck with repair, or any destructive command on the backup SD card. Do not format the WD SSD just to satisfy this workflow. If it is exFAT or another unsupported filesystem, stop and decide separately how to provide a Linux build volume.

## 3. Run the M1 preflight

Set BUILD_ROOT to the new build directory on the mounted WD filesystem. The preflight verifies:

- Fedora 44 and AArch64;
- at least 2 CPU cores;
- at least 7 GiB RAM and 512 MiB currently available;
- at least 8 GiB configured swap and 4 GiB currently free;
- at least 100 GB free on a filesystem separate from the internal root disk;
- ext4, XFS or Btrfs;
- rootless Podman storage is located on that build filesystem;
- the build filesystem is not on the stable backup-card device.

Run:

    BUILD_ROOT=/mnt/wd-build-ssd/asahi-kicksecure-build bash scripts/preflight-builder.sh

It is safe to run repeatedly. It creates only the project build directory and Podman storage directories on the selected build filesystem after verifying the mount and device ancestry. It does not install host packages or compile.

## 4. Pull the container image

Run as your normal unprivileged admin account:

    BUILD_ROOT=/mnt/wd-build-ssd/asahi-kicksecure-build bash scripts/prepare-builder.sh

This downloads Fedora 44 ARM64 into rootless Podman storage on the WD SSD. Compiler packages and source RPM BuildRequires are installed later inside the container. No host DNF transaction or passwordless sudo is needed.

## 5. Start with source audit, not compilation

The safe first run extracts the exact source RPM and reports the kernel spec, patch directives, package flavors and 16 KB config:

    BUILD_ROOT=/mnt/wd-build-ssd/asahi-kicksecure-build bash scripts/run-local-baseline.sh

Review:

    /mnt/wd-build-ssd/asahi-kicksecure-build/source-audit/SOURCE-AUDIT.txt

This audit validates the pinned source RPM SHA-256, RPM signature and expected COPR key fingerprint before extracting the payload. It does not compile or install a kernel.

## 6. Compile the unchanged baseline only after reviewing the audit

The baseline is not a hardened kernel. If the source audit proves that the spec selects the correct Fedora 44 16 KB Asahi packages and the build inputs look correct, opt in explicitly:

    CONFIRM_BASELINE_BUILD=YES BUILD_ROOT=/mnt/wd-build-ssd/asahi-kicksecure-build bash scripts/run-local-baseline.sh

The M1 profile compiles with one job. The build can be slow and may use substantial swap. Watch memory pressure and temperature. Stop if the system starts thrashing, reports OOM errors, or the external SSD disconnects. A failed build can be retried; its log and work tree remain on the scratch SSD.

RPM packages and logs stay on the scratch SSD under `artifacts/` and `logs/`. Nothing is installed, no boot entry is selected, and the original Fedora kernels remain untouched.

## Persistent caches for repeat runs

The self-hosted runner uses the scratch SSD as its cache store rather than GitHub-hosted cache storage:

- Podman images and layers persist under `$BUILD_ROOT/podman-storage`.
- DNF metadata and downloaded RPMs persist under `$BUILD_ROOT/dnf-cache` (`/work/dnf-cache` in the container); DNF is configured with `keepcache=True` and a six-hour metadata expiry.
- The verified source RPM persists under `$BUILD_ROOT/source` and is rechecked by SHA-256, signature and NEVRA on every run.
- The rpmbuild tree, logs and output artifacts remain under `$BUILD_ROOT`.

This avoids repeatedly downloading the Fedora container and RPM dependencies. A compiler-object cache (ccache) is deliberately not enabled yet: it must be wired into the exact Fedora Asahi kernel.spec compiler invocations and validated against the build before it can be trusted. Do not add a generic GitHub `actions/cache` archive for multi-gigabyte compiler trees; the dedicated runner has persistent local storage.

## 7. Optional GitHub Actions runner

A self-hosted runner is optional for the local build. To use the workflow, register a repository-level Linux ARM64 runner with the custom label `fedora-44-kernel-builder` and the standard labels `self-hosted`, `linux` and `ARM64`. The runner must execute as an unprivileged account that can use rootless Podman and write to the scratch build directory.

The workflow routes jobs using all specified labels. GitHub documents that self-hosted jobs require a runner matching every label; jobs remain queued when no matching runner is online. Keep the runner dedicated to this repository and do not allow untrusted pull requests or fork code to execute on it. The repository is public; a self-hosted runner must only process trusted pushes to the protected main branch and deliberate maintainer dispatches.

## Remote builder profile

A dedicated Fedora 44 AArch64 machine can use the `standard` profile with at least 4 vCPUs, 14 GiB RAM and 100 GB separate scratch storage. The M1 profile uses 2 CPUs minimum, 7 GiB RAM, 8 GiB configured swap, 4 GiB free swap and one build job.

Standard private GitHub-hosted ARM64 runners provide only 2 CPUs, 8 GB RAM and 14 GB SSD, so they are not suitable for this full kernel build.
