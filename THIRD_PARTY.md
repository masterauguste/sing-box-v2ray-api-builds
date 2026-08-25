# Third-party software and provenance

## sing-box

- Upstream: <https://github.com/SagerNet/sing-box>
- Copyright: Copyright © 2022 nekohasekai
- License: GNU General Public License, version 3 or later, plus the naming
  condition reproduced in `LICENSE.sing-box`
- Use here: built without source patches using the upstream pure-Go Linux
  release tags plus `with_v2ray_api`

Every release includes `sing-box-VERSION-source.tar.gz`, produced directly by
`git archive` from the upstream tag used for that build. The precise upstream
commit is also recorded in `build-manifest.json`.

## cronet-go / Chromium

- Upstream: <https://github.com/sagernet/cronet-go>
- Use here: the prebuilt `libcronet.so` pinned by the selected sing-box source
- Provenance: the exact cronet-go commit and library SHA-256 values are recorded
  in each release's `build-manifest.json`

cronet-go and its Chromium-derived components carry their own license notices.
Their upstream source and notices are available at the exact commit recorded in
the release manifest. No cronet-go component is modified by this repository.
