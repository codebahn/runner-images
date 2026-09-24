#!/usr/bin/env bash
# Validates install-ssh-keys.sh: /etc/ssh/ssh_known_hosts contains the
# toolset's pinned keys for each host.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: ssh-keys.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup

known_hosts=$(run 'cat /etc/ssh/ssh_known_hosts' 2>/dev/null)

while IFS= read -r host; do
  while IFS= read -r key; do
    check "$host key present: ${key:0:20}..." grep -qF "$host $key" <<<"$known_hosts"
  done < <(jq -r --arg host "$host" '.ssh_known_hosts[] | select(.host==$host) | .keys[]' "$TOOLSET")
done < <(jq -r '.ssh_known_hosts[].host' "$TOOLSET")

exit "$FAILED"
