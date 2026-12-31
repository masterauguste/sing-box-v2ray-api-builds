# sing-box builds with V2Ray API

This repository publishes reproducible Linux (`amd64`, `arm64`) and Windows
(`amd64`) builds of
[SagerNet/sing-box](https://github.com/SagerNet/sing-box) with V2Ray API support
and a small, auditable managed-user patch set for Theatropolis.

Every release starts from an exact upstream release tag, vendors that tag's
exact dependencies, and applies the checked-in patches without fuzz or
three-way merging. The resulting build supports live SS2022, AnyTLS, and
Hysteria2 user updates through sing-box's SSM-style API, including per-user
traffic counters, atomic read-and-clear sampling, and termination of sessions
whose credential is revoked. A
machine-readable build manifest, corresponding patched source archive, SHA-256
checksum manifest, and RSA-PSS signature are published beside the binaries.

Only upstream release candidates (`-rc.N`) and stable releases at version 1.14
or newer are eligible. Alpha, beta, nightly, branch, and untagged builds are
never published. A scheduled GitHub Actions workflow checks upstream and builds
the newest eligible release if its current patch-set revision has not already
been published here. Patch application and managed-user tests fail closed: an
incompatible upstream release is never published without the patch.

Patched versions are intentionally distinct from official versions. For
example, an upstream RC with patch set 5 is published with a
`.theatropolis.5` suffix; upstream stable `v1.14.12` is published as
`v1.14.12-theatropolis.5`. The current patch base and CI target are `v1.14.12`.

## Verification

Download the archive, `checksums.txt`, and `checksums.txt.sig` from the same
release, then run:

```sh
openssl dgst -sha256 \
  -verify sing-box-release-signing-public.pem \
  -signature checksums.txt.sig \
  -sigopt rsa_padding_mode:pss \
  -sigopt rsa_pss_saltlen:32 \
  checksums.txt
sha256sum -c checksums.txt --ignore-missing
```

The signing public key is committed at
[`sing-box-release-signing-public.pem`](sing-box-release-signing-public.pem).
GitHub release immutability should also be enabled for this repository so a
published tag or asset cannot later be replaced.

## Build contents

Each binary archive retains the upstream layout expected by Theatropolis:

```text
sing-box-VERSION-linux-ARCH/
├── sing-box
├── libcronet.so
└── LICENSE
```

`libcronet.so` is taken from the exact `sagernet/cronet-go` commit pinned by the
selected sing-box source tree. The corresponding commits, patch-set version and
hashes, capabilities, Go version, build tags, and artifact digests are recorded
in `build-manifest.json`. Binary metadata includes
`with_theatropolis_managed_users` so consumers can reject an unpatched binary.

## Managed-user API

The existing SSM endpoints remain available. Managed AnyTLS and Hysteria2
inbounds may be listed in the SSM API service's `servers` map and use the same
user and traffic endpoints. The patch set additionally provides
`PUT /server/v1/users` to replace an inbound's complete desired user set. The
release test sends real traffic through AnyTLS and Hysteria2, verifies that
`GET /server/v1/stats?clear=true` returns nonzero per-user counters, and then
verifies that a second read returns zero. Successful manifests advertise this
contract as `traffic-reset-v1`. The API has no built-in authorization and must
be bound to a loopback address or otherwise isolated from untrusted processes.

## Licensing and attribution

sing-box is Copyright © 2022 nekohasekai and is distributed under the GNU
General Public License, version 3 or later, with the additional upstream naming
condition contained in [`LICENSE.sing-box`](LICENSE.sing-box). Each release
includes the exact upstream license and corresponding patched source archive. The build
automation and repository documentation are separately available under the MIT
license in [`LICENSE`](LICENSE). Third-party provenance is documented in
[`THIRD_PARTY.md`](THIRD_PARTY.md).

This repository and its builds are independent, unofficial, and are not
affiliated with or endorsed by SagerNet or the sing-box maintainers.
