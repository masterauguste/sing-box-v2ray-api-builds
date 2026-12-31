# Managed-user patch set

Patch set 5 extends sing-box's existing SSM API service to manage SS2022,
AnyTLS, and Hysteria2 users through one local HTTP API. It adds an idempotent
full-user-set replacement operation, shares the existing per-user traffic
counters, makes the dependency user maps safe for concurrent replacement, and
closes authenticated AnyTLS or Hysteria2 sessions when their credential is
removed or reassigned. Its release gate also exercises sing-box's native
atomic traffic read-and-clear behavior through both patched protocols.

The patch base and CI target are upstream `v1.14.12`. This revision preserves
upstream's `multiUser` Shadowsocks service, ordered SSM user list, and inbound
context user propagation while retaining live user listing and atomic
replacement. It continues to use the AnyTLS library selected by the upstream
1.14 release.

The release workflow first runs `go mod vendor` for the exact dependency
versions selected by the official upstream tag. It then applies both patches
with `git apply --check --whitespace=error-all`. Any upstream or dependency
change that makes a patch fail stops the release.

The corresponding source archive contains the already-patched sing-box source
and this directory. To reconstruct its dependency tree, run `go mod vendor`
and apply `0002-managed-user-session-safety.patch`; patch 0001 is included for
auditability and has already been applied to the archived sing-box files.
