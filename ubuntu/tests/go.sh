#!/usr/bin/env bash
# Validates install-go.sh: go versions from the toolset installed into
# /opt/hostedtoolcache/go/<version>/<arch> with .complete markers and working binaries.
set -uo pipefail

IMAGE="${1:?usage: go.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset
detect_arch

mapfile -t versions < <(jq -r '.toolcache[] | select(.name=="go") | .versions[].version' "$TOOLSET")

for version in "${versions[@]}"; do
  dir="/opt/hostedtoolcache/go/$version/$ARCH"

  if run "test -f '${dir}.complete'" 2>/dev/null; then
    pass "go $version has .complete marker for $ARCH"
  else
    fail "go $version has .complete marker for $ARCH"
  fi

  if go_version=$(run "'$dir/bin/go' version" 2>/dev/null) && [[ "$go_version" == *"go$version"* ]]; then
    pass "go $version binary reports correct version ($go_version)"
  else
    fail "go $version binary reports correct version"
  fi
done

exit "$FAILED"
