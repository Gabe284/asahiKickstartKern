# Source provenance and verification

The baseline package identity is recorded in manifests/source.env.

## Fedora Asahi Fedora 44 source RPM

The user's Fedora Asahi Remix 44 machine downloaded and verified:

- SRPM: kernel-7.3.9-400.asahi.fc44.src.rpm
- Package NEVRA: kernel-7.3.9-400.asahi.fc44.src
- SHA-256: e5e64c84c80ae0471ae43b6af22910e13e6c96df38832a97418e31b3895ac1b6
- RPM signature key fingerprint: 9E4DF9135D39DDFFC77B514EB2D8704E00C08EA0

The checksum and RPM signature were verified on the user's host. A rebuild must independently retrieve the same bytes, verify this exact SHA-256 and validate the RPM signature.

## COPR signing-key cross-check

On 2026-12-29, the public key block served from the Fedora Asahi COPR results root was inspected:

https://copr-be.cloud.fedoraproject.org/results/@asahi/kernel/pubkey.gpg

GnuPG parsed the key as:

- User ID: @asahi_kernel (None) <@asahi#kernel@copr.fedorahosted.org>
- Algorithm: RSA 2048
- Created: 2022-12-22
- Expiration: 2027-12-21
- Fingerprint: 9E4DF9135D39DDFFC77B514EB2D8704E00C08EA0

This fingerprint exactly matches the fingerprint printed by rpmkeys on the user's machine. This confirms the installed RPM key is the public key currently published at the project's COPR results root. Because the package and key are served by the same COPR service, this is not an independent out-of-band identity channel; retain the checksum and signature checks and do not disable GPG verification.

## Important build-ID distinction

Do not identify the user's Fedora 44 SRPM with COPR build ID 11559675. The public COPR srpm-builds/11559675 directory lists `kernel-7.3.9-400.asahi.fc45.src.rpm`, which is a Fedora 45 source package. It is not the user's Fedora 44 `fc44` source package.

The exact Fedora 44 COPR build ID for the user's `kernel-7.3.9-400.asahi.fc44.src.rpm` has not yet been independently recorded. The authoritative local source identity for this project is therefore the exact Fedora 44 SRPM filename, NEVRA, SHA-256 and verified signature—not the Fedora 45 build ID.

## Builder requirements

The source RPM is downloaded from the enabled @asahi/kernel COPR repository using DNF5. The runner must have the Fedora 44 repository configured with GPG checking enabled and the official COPR key installed. Do not turn off GPG checking to work around a download or signature failure.

Before a baseline build, confirm that the SRPM downloaded by the runner has the exact manifest checksum and signature. Never substitute a Fedora 45 SRPM or a generic upstream kernel archive.
