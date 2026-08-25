# Security policy

This repository does not accept arbitrary source refs or user-supplied build
flags. The automated workflow selects only published SagerNet/sing-box tags
matching a stable or `-rc.N` semantic version at 1.14 or newer.

Release artifacts are checksummed and the checksum manifest is signed with a
repository-specific offline-generated RSA key. The private key is stored only
as a GitHub Actions secret and in the maintainer's local credential backup; it
must never be committed.

The managed-user patch is applied only after vendoring the exact dependencies
selected by the upstream tag. Patch application uses strict whitespace and
context checks. The workflow runs race-enabled package tests, starts the built
binary, and exercises AnyTLS and Hysteria2 list/add/replace/delete operations
before publishing. Any failure stops before signing and release.

The managed-user HTTP service is an administrative interface and does not add
authentication to the upstream SSM API. Deployments must keep it on loopback or
behind an equivalently private local boundary; it must never be exposed through
a public reverse proxy.

Please report suspected build or release compromise privately through GitHub's
security advisory feature. Include the affected release tag and artifact
digest.
