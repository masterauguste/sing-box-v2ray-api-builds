# Security policy

This repository does not accept arbitrary source refs or user-supplied build
flags. The automated workflow selects only published SagerNet/sing-box tags
matching a stable or `-rc.N` semantic version at 1.14 or newer.

Release artifacts are checksummed and the checksum manifest is signed with a
repository-specific offline-generated RSA key. The private key is stored only
as a GitHub Actions secret and in the maintainer's local credential backup; it
must never be committed.

Please report suspected build or release compromise privately through GitHub's
security advisory feature. Include the affected release tag and artifact
digest.

