# Patch policy

This directory starts empty intentionally.

Each proposed patch must include:

- immutable upstream URL and commit/tag identity;
- license and copyright provenance;
- exact target kernel version;
- rationale and threat model;
- applicability result against the pinned Fedora Asahi source;
- config dependencies and hardware implications;
- build and runtime test evidence.

Do not import the entirety of a VM-oriented Kicksecure configuration into this host kernel. Do not apply linux-hardened patches to the 7.3.9 Asahi tree without a demonstrated clean application and a full compatibility review.
