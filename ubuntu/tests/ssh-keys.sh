#!/usr/bin/env bash
# Validates install-ssh-keys.sh: /etc/ssh/ssh_known_hosts contains the
# toolset's pinned keys for each host.
set -uo pipefail

IMAGE="${1:?usage: ssh-keys.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset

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
