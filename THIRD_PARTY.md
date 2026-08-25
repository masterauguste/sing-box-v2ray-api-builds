# Third-party software and provenance

## sing-box

- Upstream: <https://github.com/SagerNet/sing-box>
- Copyright: Copyright © 2022 nekohasekai
- License: GNU General Public License, version 3 or later, plus the naming
  condition reproduced in `LICENSE.sing-box`
- Use here: built from upstream pure-Go Linux release tags with
  `with_v2ray_api` and the checked-in Theatropolis managed-user patch set

Every release includes `sing-box-VERSION-source.tar.gz`, containing the exact
upstream tree with the sing-box portion of the patch applied and the complete
patch set included for audit and dependency reconstruction. The precise
upstream commit and patch hashes are recorded in `build-manifest.json`.

## sing-anytls and sing-quic

- Upstreams: <https://github.com/anytls/sing-anytls> and
  <https://github.com/SagerNet/sing-quic>
- Use here: exact module versions selected by the sing-box upstream tag, with
  narrowly scoped concurrency and authenticated-session revocation changes
- Provenance: the dependency patch and its SHA-256 digest are included in every
  corresponding source archive and build manifest

## cronet-go / Chromium

- Upstream: <https://github.com/sagernet/cronet-go>
- Use here: the prebuilt `libcronet.so` pinned by the selected sing-box source
- Provenance: the exact cronet-go commit and library SHA-256 values are recorded
  in each release's `build-manifest.json`

cronet-go and its Chromium-derived components carry their own license notices.
Their upstream source and notices are available at the exact commit recorded in
the release manifest. No cronet-go component is modified by this repository.
