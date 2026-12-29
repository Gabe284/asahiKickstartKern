# ARM64 builder requirements

The kernel build must not run on the user's M1 Mac mini's internal filesystem: it has limited free space. The 1 TB SD-card device is reserved exclusively for backups and must never be formatted, repartitioned, write-tested, mounted as build storage, or used for source/build output.

## Required runner

Register a disposable or dedicated Fedora 44 AArch64 Linux runner with these GitHub labels:

- self-hosted
- Linux
- ARM64
- fedora-44-kernel-builder

Minimum recommended resources for the baseline RPM build:

- 4 or more vCPUs;
- at least 14 GiB available RAM (16 GiB class machine);
- at least 100 GB free build filesystem space; 150 GB total SSD is a practical target;
- working Fedora 44 repositories and the @asahi/kernel COPR repo;
- dnf5, dnf5-plugins (including download and builddep), rpm-build, rpmdevtools, rpmdev-setuptree, rpmkeys, cpio, gcc, make, git, python3, and sudo;
- non-interactive sudo for DNF build dependency installation;
- runner workspace located on the large scratch filesystem.

The preflight script enforces Fedora 44, AArch64, at least 4 CPUs, at least 14 GiB RAM, and at least 100 GB free in RUNNER_TEMP (or BUILD_ROOT).

## GitHub-hosted runners

Do not use the standard private-repository ubuntu-24.04-arm runner for a full kernel build: GitHub documents it as a 2-vCPU, 8-GB-RAM, 14-GB-SSD machine. GitHub larger runners can provide 4 vCPUs, 16 GB RAM and 150 GB SSD, but larger runners require eligible GitHub Team / Enterprise Cloud plans. If using a configured larger runner rather than a self-hosted Fedora builder, adapt the workflow deliberately; this scaffold's build script currently expects Fedora 44 and the Asahi COPR repository.

## Isolation and trust

- Use an ephemeral VM or disposable runner image where possible.
- Do not store signing private keys or long-lived PATs on the runner.
- Do not make the runner available to untrusted pull-request workflows.
- The baseline build workflow is workflow_dispatch only; it is not triggered by pushes or pull requests.
- Limit repository Actions permissions to read-only.
- Review runner logs before retaining or reusing the machine.
