#!/usr/bin/env bash
# Writes /etc/ssh/ssh_known_hosts from the toolset's ssh_known_hosts list.
# For hosts with a verify_url, the pinned keys must match byte-identical
# against a live API fetch (no ssh-keyscan TOFU); build fails on mismatch.
# Usage: install-ssh-keys.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-ssh-keys.sh <toolset.json>}"

known_hosts=/etc/ssh/ssh_known_hosts
mkdir -p "$(dirname "$known_hosts")"
: >"$known_hosts"

while IFS= read -r host; do
  verify_url=$(jq -r --arg host "$host" \
    '.ssh_known_hosts[] | select(.host==$host) | .verify_url // empty' "$TOOLSET")
  pinned_keys=$(jq -r --arg host "$host" \
    '.ssh_known_hosts[] | select(.host==$host) | .keys[]' "$TOOLSET")

  if [[ -n "$verify_url" ]]; then
    live_keys=$(curl -fsSL --max-time 30 "$verify_url" | jq -r '.ssh_keys[]' | sort)
    sorted_pinned=$(sort <<<"$pinned_keys")
    if [[ "$live_keys" != "$sorted_pinned" ]]; then
      echo "pinned ssh keys for $host do not match $verify_url" >&2
      exit 1
    fi
  fi

  while IFS= read -r key; do
    [[ -n "$key" ]] && echo "$host $key" >>"$known_hosts"
  done <<<"$pinned_keys"
done < <(jq -r '.ssh_known_hosts[].host' "$TOOLSET")

chmod 0644 "$known_hosts"
