# sing-box builds with V2Ray API

This repository publishes reproducible Linux `amd64` and `arm64` builds of
[SagerNet/sing-box](https://github.com/SagerNet/sing-box) with one additional
official build tag: `with_v2ray_api`.

The source is not forked or patched. Every release is built from an exact
upstream release tag using the upstream default Linux build tags, the upstream
`with_purego` Linux release variant, and `with_v2ray_api`. A machine-readable
build manifest, corresponding source archive, SHA-256 checksum manifest, and
RSA-PSS signature are published beside the binaries.

Only upstream release candidates (`-rc.N`) and stable releases at version 1.14
or newer are eligible. Alpha, beta, nightly, branch, and untagged builds are
never published. A scheduled GitHub Actions workflow checks upstream and builds
the newest eligible release if it has not already been published here.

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
selected sing-box source tree. The corresponding commits, Go version, build
tags, and artifact digests are recorded in `build-manifest.json`.

## Licensing and attribution

sing-box is Copyright © 2022 nekohasekai and is distributed under the GNU
General Public License, version 3 or later, with the additional upstream naming
condition contained in [`LICENSE.sing-box`](LICENSE.sing-box). Each release
includes the exact upstream license and corresponding source archive. The build
automation and repository documentation are separately available under the MIT
license in [`LICENSE`](LICENSE). Third-party provenance is documented in
[`THIRD_PARTY.md`](THIRD_PARTY.md).

This repository and its builds are independent, unofficial, and are not
affiliated with or endorsed by SagerNet or the sing-box maintainers.
