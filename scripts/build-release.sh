#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 4 ]]; then
  echo "usage: build-release.sh <upstream-vVERSION> <release-vVERSION> <upstream-source> <output-directory>" >&2
  exit 2
fi

upstream_tag="$1"
release_tag="$2"
source_dir="$(cd "$3" && pwd)"
output_dir="$4"

if [[ ! "$upstream_tag" =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)(-rc\.[0-9]+)?$ ]]; then
  echo "unsupported upstream tag: $upstream_tag" >&2
  exit 1
fi
if (( BASH_REMATCH[1] < 1 || (BASH_REMATCH[1] == 1 && BASH_REMATCH[2] < 14) )); then
  echo "sing-box 1.14 or newer is required" >&2
  exit 1
fi

upstream_version="${upstream_tag#v}"
patchset_version="$(tr -d '\r\n' <"$source_dir/.theatropolis-patchset/VERSION")"
if [[ ! "$patchset_version" =~ ^[1-9][0-9]*$ ]]; then
  echo "managed-user patch provenance is missing or invalid" >&2
  exit 1
fi
if [[ "$upstream_version" == *-rc.* ]]; then
  expected_release_tag="v${upstream_version}.theatropolis.${patchset_version}"
else
  expected_release_tag="v${upstream_version}-theatropolis.${patchset_version}"
fi
if [[ "$release_tag" != "$expected_release_tag" ]]; then
  echo "release tag $release_tag does not match $upstream_tag patch set $patchset_version" >&2
  exit 1
fi
version="${release_tag#v}"
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"

upstream_commit="$(git -C "$source_dir" rev-parse HEAD)"
tag_commit="$(git -C "$source_dir" rev-list -n 1 "$upstream_tag")"
if [[ "$upstream_commit" != "$tag_commit" ]]; then
  echo "checked-out source does not match $upstream_tag" >&2
  exit 1
fi

default_tags="$(tr -d '\r\n' <"$source_dir/release/DEFAULT_BUILD_TAGS")"
build_tags="$default_tags"
for required_tag in with_purego with_v2ray_api with_theatropolis_managed_users; do
  if [[ ",$build_tags," != *,"$required_tag",* ]]; then
    build_tags="$build_tags,$required_tag"
  fi
done
shared_ldflags="$(tr -d '\r\n' <"$source_dir/release/LDFLAGS")"
source_date_epoch="$(git -C "$source_dir" show -s --format=%ct HEAD)"
cronet_commit="$(tr -d '\r\n' <"$source_dir/.github/CRONET_GO_VERSION")"
patchset_dir="$source_dir/.theatropolis-patchset"
dependency_patch_sha256="$(sha256sum "$patchset_dir/0002-managed-user-session-safety.patch" | awk '{print $1}')"
sing_box_patch_sha256="$(sha256sum "$patchset_dir/0001-sing-box-managed-user-api.patch" | awk '{print $1}')"

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

git init -q "$work_dir/cronet-go"
git -C "$work_dir/cronet-go" remote add origin https://github.com/sagernet/cronet-go.git
git -C "$work_dir/cronet-go" sparse-checkout set --no-cone \
  /lib/linux_amd64/libcronet.so \
  /lib/linux_arm64/libcronet.so
git -C "$work_dir/cronet-go" fetch -q --depth=1 --filter=blob:none origin "$cronet_commit"
git -C "$work_dir/cronet-go" checkout -q FETCH_HEAD
if [[ "$(git -C "$work_dir/cronet-go" rev-parse HEAD)" != "$cronet_commit" ]]; then
  echo "cronet-go checkout did not match its pinned commit" >&2
  exit 1
fi

for architecture in amd64 arm64; do
  package="sing-box-${version}-linux-${architecture}"
  staging="$work_dir/staging-$architecture/$package"
  mkdir -p "$staging"

  (
    cd "$source_dir"
    GOTOOLCHAIN=local \
    CGO_ENABLED=0 \
    GOOS=linux \
    GOARCH="$architecture" \
      go build \
      -mod=vendor \
      -trimpath \
      -tags "$build_tags" \
      -ldflags "-X 'github.com/sagernet/sing-box/constant.Version=$version' $shared_ldflags -s -w -buildid=" \
      -o "$staging/sing-box" \
      ./cmd/sing-box
  )

  cp "$work_dir/cronet-go/lib/linux_${architecture}/libcronet.so" "$staging/libcronet.so"
  cp "$source_dir/LICENSE" "$staging/LICENSE"
  chmod 0755 "$staging/sing-box"
  chmod 0644 "$staging/libcronet.so" "$staging/LICENSE"

  go version -m "$staging/sing-box" | grep -F "with_v2ray_api" >/dev/null
  go version -m "$staging/sing-box" | grep -F "with_theatropolis_managed_users" >/dev/null
  if [[ "$architecture" == "amd64" && "$(go env GOHOSTOS)/$(go env GOHOSTARCH)" == "linux/amd64" ]]; then
    "$staging/sing-box" version | grep -Fx "sing-box version $version" >/dev/null
    printf '%s\n' \
      '{"experimental":{"v2ray_api":{"listen":"127.0.0.1:0","stats":{"enabled":true}}},"outbounds":[{"type":"direct","tag":"direct"}],"route":{"final":"direct"}}' \
      >"$work_dir/v2ray-api-check.json"
    "$staging/sing-box" check -c "$work_dir/v2ray-api-check.json"
  fi

  find "$work_dir/staging-$architecture" -exec touch -h -d "@$source_date_epoch" {} +
  tar \
    --sort=name \
    --owner=0 \
    --group=0 \
    --numeric-owner \
    --mtime="@$source_date_epoch" \
    -C "$work_dir/staging-$architecture" \
    -cf - \
    "$package" |
    gzip -n -9 >"$output_dir/$package.tar.gz"
done

source_staging="$work_dir/source/sing-box-${version}-source"
mkdir -p "$source_staging"
git -C "$source_dir" archive --format=tar "$upstream_commit" |
  tar -C "$source_staging" -xf -
while IFS= read -r -d '' changed_file; do
  mkdir -p "$source_staging/$(dirname "$changed_file")"
  cp "$source_dir/$changed_file" "$source_staging/$changed_file"
done < <(git -C "$source_dir" diff --name-only -z)
cp -R "$patchset_dir" "$source_staging/.theatropolis-patchset"
find "$work_dir/source" -exec touch -h -d "@$source_date_epoch" {} +
tar \
  --sort=name \
  --owner=0 \
  --group=0 \
  --numeric-owner \
  --mtime="@$source_date_epoch" \
  -C "$work_dir/source" \
  -cf - \
  "sing-box-${version}-source" |
  gzip -n -9 >"$output_dir/sing-box-${version}-source.tar.gz"

jq -n \
  --arg upstream_repository "SagerNet/sing-box" \
  --arg upstream_tag "$upstream_tag" \
  --arg upstream_commit "$upstream_commit" \
  --arg release_tag "$release_tag" \
  --arg release_version "$version" \
  --arg cronet_repository "sagernet/cronet-go" \
  --arg cronet_commit "$cronet_commit" \
  --arg go_version "$(go version | awk '{print $3}')" \
  --arg build_tags "$build_tags" \
  --argjson patchset_version "$patchset_version" \
  --arg sing_box_patch_sha256 "$sing_box_patch_sha256" \
  --arg dependency_patch_sha256 "$dependency_patch_sha256" \
  --arg amd64_binary_sha256 "$(sha256sum "$work_dir/staging-amd64/sing-box-${version}-linux-amd64/sing-box" | awk '{print $1}')" \
  --arg arm64_binary_sha256 "$(sha256sum "$work_dir/staging-arm64/sing-box-${version}-linux-arm64/sing-box" | awk '{print $1}')" \
  --arg amd64_cronet_sha256 "$(sha256sum "$work_dir/cronet-go/lib/linux_amd64/libcronet.so" | awk '{print $1}')" \
  --arg arm64_cronet_sha256 "$(sha256sum "$work_dir/cronet-go/lib/linux_arm64/libcronet.so" | awk '{print $1}')" \
  '{
    schema_version: 2,
    upstream: {repository: $upstream_repository, tag: $upstream_tag, commit: $upstream_commit},
    release: {tag: $release_tag, version: $release_version},
    patchset: {
      version: $patchset_version,
      patches: [
        {name: "0001-sing-box-managed-user-api.patch", sha256: $sing_box_patch_sha256},
        {name: "0002-managed-user-session-safety.patch", sha256: $dependency_patch_sha256}
      ],
      capabilities: ["managed-users-v1", "anytls-live-users", "hysteria2-live-users", "session-revocation-v1", "traffic-reset-v1"]
    },
    cronet: {repository: $cronet_repository, commit: $cronet_commit, sha256: {amd64: $amd64_cronet_sha256, arm64: $arm64_cronet_sha256}},
    build: {go_version: $go_version, tags: ($build_tags | split(",")), cgo_enabled: false, goos: "linux", architectures: ["amd64", "arm64"]},
    binary_sha256: {amd64: $amd64_binary_sha256, arm64: $arm64_binary_sha256}
  }' >"$output_dir/build-manifest.json"

(
  cd "$output_dir"
  sha256sum \
    "sing-box-${version}-linux-amd64.tar.gz" \
    "sing-box-${version}-linux-arm64.tar.gz" \
    "sing-box-${version}-source.tar.gz" \
    build-manifest.json >checksums.txt
)
