#!/usr/bin/env bash
# Validates install-ssh-keys.sh: /etc/ssh/ssh_known_hosts contains the
# toolset's pinned keys for github.com and codebahn.net.
# Usage: ssh-keys.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: ssh-keys.sh <image:tag>}"
UBUNTU_VERSION="${IMAGE#*:}"
TOOLSET="$(dirname "$0")/../toolsets/ubuntu-${UBUNTU_VERSION}.json"
FAILED=0

pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1"; FAILED=1; }

run() { docker run --rm "$IMAGE" bash -c "$1"; }

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  fail "image '$IMAGE' exists locally"
  echo "Build it first, e.g.: docker buildx build --load -t $IMAGE ubuntu/"
  exit 1
fi

known_hosts=$(run 'cat /etc/ssh/ssh_known_hosts' 2>/dev/null)

hosts=$(jq -r '.ssh_known_hosts[].host' "$TOOLSET")
while IFS= read -r host; do
  keys=$(jq -r --arg host "$host" '.ssh_known_hosts[] | select(.host==$host) | .keys[]' "$TOOLSET")
  while IFS= read -r key; do
    if [[ -n "$key" ]] && grep -qF "$host $key" <<<"$known_hosts"; then
      pass "$host key present: ${key:0:20}..."
    else
      fail "$host key present: ${key:0:20}..."
    fi
  done <<<"$keys"
done <<<"$hosts"

exit "$FAILED"
