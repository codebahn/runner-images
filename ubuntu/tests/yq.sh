#!/usr/bin/env bash
# Validates install-yq.sh: yq installed at the toolset's pinned version on PATH.
# Usage: yq.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: yq.sh <image:tag>}"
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

version=$(jq -r '.yq.version' "$TOOLSET")

if yq_version=$(run 'yq --version' 2>/dev/null) && [[ "$yq_version" == *"$version"* ]]; then
  pass "yq $version on PATH ($yq_version)"
else
  fail "yq $version on PATH"
fi

exit "$FAILED"
