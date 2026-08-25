#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: apply-patches.sh <upstream-source> <patch-directory>" >&2
  exit 2
fi

source_dir="$(cd "$1" && pwd)"
patch_dir="$(cd "$2" && pwd)"
patchset_version="$(tr -d '\r\n' <"$patch_dir/VERSION")"

if [[ ! "$patchset_version" =~ ^[1-9][0-9]*$ ]]; then
  echo "invalid patch-set version" >&2
  exit 1
fi

patches=(
  "$patch_dir/0001-sing-box-managed-user-api.patch"
  "$patch_dir/0002-managed-user-session-safety.patch"
)
for patch_file in "${patches[@]}"; do
  if [[ ! -f "$patch_file" ]]; then
    echo "missing managed-user patch: $patch_file" >&2
    exit 1
  fi
done

# Dependency patches deliberately target the exact modules selected by the
# upstream tag. If vendoring or any patch context changes, git apply fails and
# no release is produced.
(
  cd "$source_dir"
  GOTOOLCHAIN=local go mod vendor
  for patch_file in "${patches[@]}"; do
    git apply --check --whitespace=error-all "$patch_file"
    git apply --whitespace=error-all "$patch_file"
  done
  gofmt -w \
    adapter/ssm.go \
    protocol/anytls/inbound.go \
    protocol/hysteria2/inbound.go \
    protocol/shadowsocks/inbound_multi.go \
    service/ssmapi/api.go \
    service/ssmapi/server.go \
    service/ssmapi/user.go \
    vendor/github.com/anytls/sing-anytls/service.go \
    vendor/github.com/sagernet/sing-quic/hysteria2/service.go
  git diff --check
)

provenance_dir="$source_dir/.theatropolis-patchset"
mkdir -p "$provenance_dir"
cp \
  "$patch_dir/VERSION" \
  "$patch_dir/UPSTREAM_BASE" \
  "$patch_dir/README.md" \
  "${patches[@]}" \
  "$provenance_dir/"
(
  cd "$provenance_dir"
  sha256sum VERSION UPSTREAM_BASE ./*.patch >SHA256SUMS
)
