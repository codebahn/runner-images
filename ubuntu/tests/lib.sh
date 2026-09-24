#!/usr/bin/env bash
# Shared helpers for runner-image tests. Each test file starts one container
# from the image under test and runs every assertion through `docker exec`,
# the path act and forgejo-runner take (they never use the image entrypoint).

TESTS_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# shellcheck disable=SC2034  # read by the test files that source this
FAILED=0

pass() { printf 'PASS: %s\n' "$1"; }
# shellcheck disable=SC2034  # FAILED is read by the test files that source this
fail() {
  printf 'FAIL: %s\n' "$1"
  FAILED=1
}

# check <description> <command...>: passes when the command succeeds.
check() {
  local desc="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    pass "$desc"
  else
    fail "$desc"
  fi
}

# check_output <description> <glob> <command...>: passes when the command
# succeeds and its stdout matches the glob.
check_output() {
  local desc="$1" glob="$2" out
  shift 2
  # shellcheck disable=SC2053  # the glob is meant to be matched, not compared
  if out=$("$@" 2>/dev/null) && [[ "$out" == $glob ]]; then
    pass "$desc ($out)"
  else
    fail "$desc (got '${out:-}')"
  fi
}

run() { docker exec "$CONTAINER" bash -c "$1"; }

require_image() {
  if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    fail "image '$IMAGE' exists locally"
    echo "Build it first, e.g.: docker buildx build --load -t $IMAGE ubuntu/"
    exit 1
  fi
}

start_container() {
  CONTAINER=$(docker run -d --rm "$IMAGE" tail -f /dev/null)
  trap 'docker rm -f "$CONTAINER" > /dev/null 2>&1' EXIT
}

resolve_toolset() {
  local ubuntu_version="${IMAGE#*:}"
  TOOLSET="$TESTS_DIR/../toolsets/ubuntu-${ubuntu_version}.json"
  if [[ ! -f "$TOOLSET" ]]; then
    fail "toolset manifest found ($TOOLSET)"
    exit 1
  fi
}

# setup: what every test file needs before its first assertion.
setup() {
  require_image
  start_container
  resolve_toolset
}

# shellcheck disable=SC2034  # ARCH is read by the test files that source this
detect_arch() {
  case "$(run 'uname -m')" in
    x86_64) ARCH=x64 ;;
    aarch64) ARCH=arm64 ;;
    *)
      fail "recognized architecture"
      exit 1
      ;;
  esac
}

toolcache_versions() {
  jq -r --arg tool "$1" '.toolcache[] | select(.name==$tool) | .versions[].version' "$TOOLSET"
}
