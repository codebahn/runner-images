#!/usr/bin/env bash
# Validates install-base.sh: apt.extra packages installed, hostedtoolcache dir created.
# Usage: base.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: base.sh <image:tag>}"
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

if [[ ! -f "$TOOLSET" ]]; then
  fail "toolset manifest found ($TOOLSET)"
  exit 1
fi

while IFS= read -r pkg; do
  if run "dpkg -s '$pkg'" >/dev/null 2>&1; then
    pass "apt package '$pkg' installed"
  else
    fail "apt package '$pkg' installed"
  fi
done < <(jq -r '.apt.extra[]' "$TOOLSET")

if run 'test -d /opt/hostedtoolcache' 2>/dev/null; then
  pass "/opt/hostedtoolcache directory exists"
else
  fail "/opt/hostedtoolcache directory exists"
fi

exit "$FAILED"
