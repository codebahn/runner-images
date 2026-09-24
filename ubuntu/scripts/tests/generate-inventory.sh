#!/usr/bin/env bash
# Tests for generate-inventory.sh: deterministic output (no timestamp), correct
# header, and idempotency.
# shellcheck disable=SC2317  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Stub docker so the script doesn't need a real container.
docker() {
  local cmd="${*: -1}"
  case "$cmd" in
    'cat /etc/os-release | grep -E "^(NAME|VERSION)="')
      echo 'NAME="Ubuntu"'
      echo 'VERSION="24.04.5 LTS (Noble Numbat)"'
      ;;
    'dpkg-query -W')
      echo -e "curl\t8.5.0-2\ngit\t1:2.43.0-1ubuntu7"
      ;;
    'find /opt/hostedtoolcache -mindepth 2 -maxdepth 2 -type d | sort')
      echo "/opt/hostedtoolcache/go/1.26.8"
      echo "/opt/hostedtoolcache/node/24.21.0"
      ;;
    'docker --version') echo "Docker version 29.1.3" ;;
    'docker buildx version') echo "github.com/docker/buildx 0.30.1" ;;
    'docker compose version') echo "Docker Compose version 2.40.3" ;;
    'git --version') echo "git version 2.43.0" ;;
    'git lfs version') echo "git-lfs/3.4.1" ;;
    'yq --version') echo "yq version v4.53.6" ;;
    *)
      echo "docker stub: unexpected command: $cmd" >&2
      return 1
      ;;
  esac
}
export -f docker

setup() {
  new_case
  mkdir -p "$CASE/inventory"
}

test_no_timestamp_in_output() {
  setup
  run_script generate-inventory.sh test:24.04 24.04
  assert_status 0
  out="$CASE/inventory/ubuntu-24.04.txt"
  if grep -q 'Generated:' "$out"; then
    fail "output contains a timestamp"
  fi
}

test_header_uses_version() {
  setup
  run_script generate-inventory.sh test:24.04 24.04
  assert_status 0
  out="$CASE/inventory/ubuntu-24.04.txt"
  if ! head -1 "$out" | grep -q '# Inventory: ubuntu-24.04'; then
    fail "header should be '# Inventory: ubuntu-24.04', got: $(head -1 "$out")"
  fi
}

test_idempotent() {
  setup
  run_script generate-inventory.sh test:24.04 24.04
  first=$(cat "$CASE/inventory/ubuntu-24.04.txt")
  run_script generate-inventory.sh test:24.04 24.04
  second=$(cat "$CASE/inventory/ubuntu-24.04.txt")
  assert_eq "$first" "$second" "two runs produce identical output"
}

run_tests
