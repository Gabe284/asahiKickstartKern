# Source provenance and verification

The baseline package identity is recorded in manifests/source.env.

The user's Fedora machine reported:

- SRPM: kernel-7.3.9-400.asahi.fc44.src.rpm
- SHA-256: e5e64c84c80ae0471ae43b6af22910e13e6c96df38832a97418e31b3895ac1b6
- RPM signature key fingerprint shown by local rpmkeys: 9e4df9135d39ddffc77b514eb2d8704e00c08ea0

The local RPM verification passed on the user's machine. The builder must independently verify the downloaded bytes and RPM signature. Before treating the publisher identity as fully verified, compare the fingerprint to the official Fedora Asahi COPR public key obtained over an independent trusted channel. A successful local RPM signature check only proves trust relative to the local RPM keyring.

The source RPM is downloaded from the enabled @asahi/kernel COPR repository using DNF5. The runner must have the repository configured with GPG checking enabled and the official COPR key installed. Do not turn off GPG checking to work around a download or signature failure.
