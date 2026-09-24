#!/usr/bin/env bash
# Validates install-go.sh: go versions from the toolset installed into
# /opt/hostedtoolcache/go/<version>/<arch> with .complete markers and working binaries.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: go.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup
detect_arch

for version in $(toolcache_versions go); do
  dir="/opt/hostedtoolcache/go/$version/$ARCH"
  check "go $version has .complete marker for $ARCH" run "test -f '${dir}.complete'"
  check_output "go $version binary reports correct version" "*go$version*" run "'$dir/bin/go' version"
done

exit "$FAILED"
