# GitHub Actions status

## Initial failures

The initial GitHub-hosted validation workflow failed before executing any steps. The GitHub job records exposed no runner assignment, no step summaries and no log URL. A retry also failed without exposing job logs. The baseline workflow was not dispatched and no kernel build ran.

The connector does not expose the underlying GitHub startup failure message, so the precise cause cannot be established from the available run metadata. It may be a repository/account Actions runner policy or billing restriction; do not assume a source/build-script failure.

## Current routing decision

The latest validation run is still queued, with no runner job logs or steps. The dedicated self-hosted runner has not yet picked up the job. A runner must be registered, online, and carry every requested label before GitHub can schedule it; see the runner setup below and the official GitHub documentation.

Both validation and build workflows now target the dedicated self-hosted Fedora 44 ARM64 runner. This avoids private GitHub-hosted runner compute usage and keeps build execution on a controlled machine.

The validation workflow intentionally does not run on pull requests because the self-hosted runner must never execute untrusted fork code. It runs only on pushes to main and manual dispatches. Repository Actions permissions are read-only. The repository is now public: keep the runner dedicated, never enable pull-request execution on it, and restrict main-branch writes/dispatch rights to trusted maintainers.

## Diagnostic steps if a runner job does not start

1. Open repository Settings → Actions → Runners and confirm the runner is online.
2. Confirm it has all labels: self-hosted, linux, ARM64, fedora-44-kernel-builder.
3. Open Actions → failed run → job details. Read the "Set up job" error.
4. Review Settings → Actions → General for allowed actions and runner group restrictions.
5. Review account Settings → Billing & licensing → Usage for Actions included compute usage and budgets. GitHub Free includes an amount of private-repository Actions compute usage; when included usage is exhausted and no valid payment method is on file, additional usage is blocked.
6. Re-run validation after resolving the startup issue.

GitHub documentation: https://docs.github.com/en/actions/how-tos/troubleshoot-workflows

## Persistent build caches

The baseline container keeps Podman layers, DNF metadata and downloaded RPMs, and the pinned source RPM on the dedicated scratch filesystem between runs. DNF now uses `keepcache=True` with a six-hour metadata expiry. Compiler-object caching is deferred until it is proven compatible with the exact Fedora Asahi kernel.spec build commands; a large remote Actions cache is not used for this persistent self-hosted runner.
