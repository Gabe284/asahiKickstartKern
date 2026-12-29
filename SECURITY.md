# Security policy

## Scope

This repository is experimental and is not currently a supported kernel distribution. Do not use it as the sole kernel on a production or irreplaceable system.

## Reporting

For security-sensitive reports, use GitHub's private vulnerability reporting feature if it is enabled for this public repository, or contact the maintainers through a trusted private channel. Do not open a public issue containing secrets, private signing material, exploit payloads, or personal data.

## Release policy

No RPM is a trusted release unless all of the following have been completed:

1. Upstream source identity and signature are independently verified.
2. Every patch is reviewed for provenance, applicability and security impact.
3. The resulting .config is diffed against the exact Fedora Asahi baseline.
4. ARM64/16 KiB build and package checks pass.
5. Hardware smoke tests pass on a recoverable device while the stock kernel remains installed.
6. Release artifacts are checksummed and signed using a key kept outside ordinary CI jobs.
