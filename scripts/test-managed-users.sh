#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: test-managed-users.sh <patched-source>" >&2
  exit 2
fi

source_dir="$(cd "$1" && pwd)"
work_dir="$(mktemp -d)"
pids=()
cleanup() {
  for pid in "${pids[@]}"; do
    kill "$pid" 2>/dev/null || true
  done
  for pid in "${pids[@]}"; do
    wait "$pid" 2>/dev/null || true
  done
  rm -rf "$work_dir"
}
trap cleanup EXIT

(
  cd "$source_dir"
  go test -mod=vendor -race \
    ./protocol/anytls \
    ./protocol/hysteria2 \
    ./protocol/shadowsocks \
    ./service/ssmapi
  CGO_ENABLED=0 go build \
    -mod=vendor \
    -trimpath \
    -tags with_purego,with_quic,with_v2ray_api \
    -o "$work_dir/sing-box" \
    ./cmd/sing-box
)

openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$work_dir/key.pem" \
  -out "$work_dir/cert.pem" \
  -days 1 \
  -subj /CN=localhost >/dev/null 2>&1

cat >"$work_dir/config.json" <<EOF
{
  "log": {"level": "warn"},
  "inbounds": [
    {
      "type": "anytls",
      "tag": "anytls-in",
      "listen": "127.0.0.1",
      "listen_port": 29443,
      "users": [{"name": "anytls-initial", "password": "anytls-initial-password"}],
      "tls": {"enabled": true, "certificate_path": "$work_dir/cert.pem", "key_path": "$work_dir/key.pem"}
    },
    {
      "type": "hysteria2",
      "tag": "hy2-in",
      "listen": "127.0.0.1",
      "listen_port": 29444,
      "users": [{"name": "hy2-initial", "password": "hy2-initial-password"}],
      "tls": {"enabled": true, "certificate_path": "$work_dir/cert.pem", "key_path": "$work_dir/key.pem"}
    }
  ],
  "services": [
    {
      "type": "ssm-api",
      "tag": "managed-users",
      "listen": "127.0.0.1",
      "listen_port": 29090,
      "servers": {"/anytls": "anytls-in", "/hy2": "hy2-in"}
    }
  ],
  "outbounds": [{"type": "direct", "tag": "direct"}],
  "route": {"final": "direct"}
}
EOF

"$work_dir/sing-box" check -c "$work_dir/config.json"
"$work_dir/sing-box" run -c "$work_dir/config.json" >"$work_dir/server.log" 2>&1 &
server_pid=$!
pids+=("$server_pid")

for _ in {1..50}; do
  if curl --fail --silent http://127.0.0.1:29090/anytls/server/v1/ >/dev/null; then
    break
  fi
  if ! kill -0 "$server_pid" 2>/dev/null; then
    cat "$work_dir/server.log" >&2
    exit 1
  fi
  sleep 0.1
done

assert_traffic_reset() {
  local endpoint="$1"
  local username="$2"
  local first second
  first="$(curl --fail --silent --show-error \
    "http://127.0.0.1:29090/${endpoint}/server/v1/stats?clear=true")"
  jq -e --arg username "$username" '
    [.users[] | select(.username == $username)] as $matched |
    ($matched | length) == 1 and
    (($matched[0].uplinkBytes + $matched[0].downlinkBytes) > 0) and
    ($matched[0] | has("uPSK") | not)
  ' <<<"$first" >/dev/null

  second="$(curl --fail --silent --show-error \
    "http://127.0.0.1:29090/${endpoint}/server/v1/stats?clear=true")"
  jq -e --arg username "$username" '
    [.users[] | select(.username == $username)] as $matched |
    ($matched | length) == 1 and
    $matched[0].uplinkBytes == 0 and
    $matched[0].downlinkBytes == 0 and
    ($matched[0] | has("uPSK") | not)
  ' <<<"$second" >/dev/null
}

anytls_users="$(curl --fail --silent http://127.0.0.1:29090/anytls/server/v1/users)"
jq -e '.users == [{username:"anytls-initial",uPSK:"anytls-initial-password",downlinkBytes:0,uplinkBytes:0,downlinkPackets:0,uplinkPackets:0,tcpSessions:0,udpSessions:0}]' \
  <<<"$anytls_users" >/dev/null

status="$(curl --fail --silent \
  -X POST \
  -H 'Content-Type: application/json' \
  --data '{"username":"anytls-added","uPSK":"anytls-added-password"}' \
  -o /dev/null \
  -w '%{http_code}' \
  http://127.0.0.1:29090/anytls/server/v1/users)"
[[ "$status" == 201 ]]
curl --fail --silent http://127.0.0.1:29090/anytls/server/v1/users |
  jq -e '[.users[].username] | sort == ["anytls-added","anytls-initial"]' >/dev/null

status="$(curl --fail --silent \
  -X PUT \
  -H 'Content-Type: application/json' \
  --data '{"users":[{"username":"hy2-replaced","uPSK":"hy2-replaced-password"}]}' \
  -o /dev/null \
  -w '%{http_code}' \
  http://127.0.0.1:29090/hy2/server/v1/users)"
[[ "$status" == 204 ]]
curl --fail --silent http://127.0.0.1:29090/hy2/server/v1/users |
  jq -e '.users | length == 1 and .[0].username == "hy2-replaced" and .[0].uPSK == "hy2-replaced-password"' >/dev/null

curl --fail --silent -X DELETE \
  http://127.0.0.1:29090/anytls/server/v1/users/anytls-initial \
  -o /dev/null
curl --fail --silent http://127.0.0.1:29090/anytls/server/v1/users |
  jq -e '[.users[].username] == ["anytls-added"]' >/dev/null

cat >"$work_dir/anytls-client.json" <<EOF
{
  "log": {"level": "warn"},
  "inbounds": [{"type": "socks", "tag": "socks-in", "listen": "127.0.0.1", "listen_port": 29101}],
  "outbounds": [{
    "type": "anytls",
    "tag": "proxy",
    "server": "127.0.0.1",
    "server_port": 29443,
    "password": "anytls-added-password",
    "tls": {"enabled": true, "server_name": "localhost", "insecure": true}
  }],
  "route": {"final": "proxy"}
}
EOF

cat >"$work_dir/hy2-client.json" <<EOF
{
  "log": {"level": "warn"},
  "inbounds": [{"type": "socks", "tag": "socks-in", "listen": "127.0.0.1", "listen_port": 29102}],
  "outbounds": [{
    "type": "hysteria2",
    "tag": "proxy",
    "server": "127.0.0.1",
    "server_port": 29444,
    "password": "hy2-replaced-password",
    "tls": {"enabled": true, "server_name": "localhost", "insecure": true}
  }],
  "route": {"final": "proxy"}
}
EOF

python3 -m http.server 29180 --bind 127.0.0.1 >"$work_dir/http.log" 2>&1 &
pids+=("$!")

"$work_dir/sing-box" run -c "$work_dir/anytls-client.json" >"$work_dir/anytls-client.log" 2>&1 &
anytls_client_pid=$!
pids+=("$anytls_client_pid")
sleep 0.5
curl --fail --silent --show-error \
  --socks5-hostname 127.0.0.1:29101 \
  http://127.0.0.1:29180/ >/dev/null
assert_traffic_reset anytls anytls-added
curl --fail --silent -X DELETE \
  http://127.0.0.1:29090/anytls/server/v1/users/anytls-added \
  -o /dev/null
sleep 0.5
if curl --fail --silent --max-time 2 \
  --socks5-hostname 127.0.0.1:29101 \
  http://127.0.0.1:29180/ >/dev/null 2>&1; then
  echo "AnyTLS revoked session remained usable" >&2
  exit 1
fi
kill "$anytls_client_pid"
wait "$anytls_client_pid" 2>/dev/null || true

"$work_dir/sing-box" run -c "$work_dir/hy2-client.json" >"$work_dir/hy2-client.log" 2>&1 &
hy2_client_pid=$!
pids+=("$hy2_client_pid")
sleep 0.5
curl --fail --silent --show-error \
  --socks5-hostname 127.0.0.1:29102 \
  http://127.0.0.1:29180/ >/dev/null
assert_traffic_reset hy2 hy2-replaced
curl --fail --silent -X DELETE \
  http://127.0.0.1:29090/hy2/server/v1/users/hy2-replaced \
  -o /dev/null
sleep 0.5
if curl --fail --silent --max-time 2 \
  --socks5-hostname 127.0.0.1:29102 \
  http://127.0.0.1:29180/ >/dev/null 2>&1; then
  echo "Hysteria2 revoked session remained usable" >&2
  exit 1
fi
