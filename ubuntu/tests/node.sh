#!/usr/bin/env bash
# Validates install-node.sh: node versions from the toolset installed into
# /opt/hostedtoolcache/node/<version>/<arch> with .complete markers, working
# binaries, and the default major version on PATH.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: node.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup
detect_arch

default_major=$(jq -r '.node.default' "$TOOLSET")

for version in $(toolcache_versions node); do
  dir="/opt/hostedtoolcache/node/$version/$ARCH"
  check "node $version has .complete marker for $ARCH" run "test -f '${dir}.complete'"
  check_output "node $version binary reports correct version" "v$version" run "'$dir/bin/node' --version"
done

check_output "default node major ($default_major) is on PATH" "v$default_major.*" run 'node --version'
# act mounts a volume over /opt/hostedtoolcache, so PATH node must not resolve into it
# shellcheck disable=SC2016  # single quotes are intentional: the case runs inside docker exec
check "PATH node lives outside the toolcache" run 'case "$(readlink -f "$(command -v node)")" in /opt/hostedtoolcache/*) exit 1 ;; esac'
check_output "npm on PATH" "[0-9]*.[0-9]*.[0-9]*" run 'npm --version'

exit "$FAILED"
