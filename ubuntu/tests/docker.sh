#!/usr/bin/env bash
# Validates install-docker.sh: docker CLI and docker.plugins from the toolset installed.
# Usage: docker.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: docker.sh <image:tag>}"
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

if run 'docker --version' >/dev/null 2>&1; then
  pass "docker CLI installed"
else
  fail "docker CLI installed"
fi

while IFS= read -r plugin; do
  case "$plugin" in
    buildx)
      if run 'docker buildx version' >/dev/null 2>&1; then
        pass "docker plugin 'buildx' installed"
      else
        fail "docker plugin 'buildx' installed"
      fi
      ;;
    compose-v2)
      if run 'docker compose version' >/dev/null 2>&1; then
        pass "docker plugin 'compose-v2' installed"
      else
        fail "docker plugin 'compose-v2' installed"
      fi
      ;;
    *)
      fail "unknown docker plugin '$plugin' in toolset"
      ;;
  esac
done < <(jq -r '.docker.plugins[]' "$TOOLSET")

exit "$FAILED"
