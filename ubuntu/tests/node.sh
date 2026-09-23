#!/usr/bin/env bash
# Validates install-node.sh: node versions from the toolset installed into
# /opt/hostedtoolcache/node/<version>/<arch> with .complete markers, working
# binaries, and the default major version symlinked onto PATH.
# Usage: node.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: node.sh <image:tag>}"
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
