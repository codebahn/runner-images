#!/usr/bin/env bash
# Validates install-node.sh: node versions from the toolset installed into
# /opt/hostedtoolcache/node/<version>/<arch> with .complete markers, working
# binaries, and the default major version symlinked onto PATH.
set -uo pipefail

IMAGE="${1:?usage: node.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset
detect_arch

mapfile -t versions < <(jq -r '.toolcache[] | select(.name=="node") | .versions[].version' "$TOOLSET")
default_major=$(jq -r '.node.default' "$TOOLSET")

for version in "${versions[@]}"; do
  dir="/opt/hostedtoolcache/node/$version/$ARCH"

  if run "test -f '${dir}.complete'" 2>/dev/null; then
    pass "node $version has .complete marker for $ARCH"
  else
    fail "node $version has .complete marker for $ARCH"
  fi

  if node_version=$(run "'$dir/bin/node' --version" 2>/dev/null) && [[ "$node_version" == "v$version" ]]; then
    pass "node $version binary reports correct version ($node_version)"
  else
    fail "node $version binary reports correct version"
  fi
done

if node_version=$(run 'node --version' 2>/dev/null) && [[ "$node_version" == v"$default_major".* ]]; then
  pass "default node major ($default_major) is on PATH ($node_version)"
else
  fail "default node major ($default_major) is on PATH"
fi

exit "$FAILED"
