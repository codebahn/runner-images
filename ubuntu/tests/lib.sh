#!/usr/bin/env bash
# Shared helpers for runner-image tests.

FAILED=0

pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1"; FAILED=1; }

run() { docker run --rm "$IMAGE" bash -c "$1"; }

require_image() {
  if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    fail "image '$IMAGE' exists locally"
    echo "Build it first, e.g.: docker buildx build --load -t $IMAGE ubuntu/"
    exit 1
  fi
}

resolve_toolset() {
  local ubuntu_version="${IMAGE#*:}"
  TOOLSET="$(dirname "${BASH_SOURCE[1]}")/../toolsets/ubuntu-${ubuntu_version}.json"
  if [[ ! -f "$TOOLSET" ]]; then
    fail "toolset manifest found ($TOOLSET)"
    exit 1
  fi
}

detect_arch() {
  case "$(run 'uname -m')" in
    x86_64) ARCH=x64 ;;
    aarch64) ARCH=arm64 ;;
    *) fail "recognized architecture"; exit 1 ;;
  esac
}
