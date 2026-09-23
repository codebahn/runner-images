#!/usr/bin/env bash
# Validates install-go.sh: go versions from the toolset installed into
# /opt/hostedtoolcache/go/<version>/<arch> with .complete markers and working binaries.
# Usage: go.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: go.sh <image:tag>}"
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

case "$(run 'uname -m')" in
  x86_64) ARCH=x64 ;;
  aarch64) ARCH=arm64 ;;
  *) fail "recognized architecture"; exit 1 ;;
esac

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
