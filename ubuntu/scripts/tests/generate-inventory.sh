#!/usr/bin/env bash
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Stub docker so the script doesn't need a real container (D012).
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
    'node --version') echo "v24.21.0" ;;
    'npm --version') echo "11.6.0" ;;
    'python3 --version') echo "Python 3.12.3" ;;
    'pipx --version') echo "1.4.3" ;;
    'gcc --version | head -1') echo "gcc (Ubuntu 13.3.0) 13.3.0" ;;
    'jq --version') echo "jq-1.7" ;;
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
  if [[ "$(head -1 "$out")" != *'# Inventory: ubuntu-24.04'* ]]; then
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

line_of() { grep -n -m1 -x "$1" "$out" | cut -d: -f1; } # <heading>: its line number in $out, empty if absent

test_tool_versions_come_before_the_package_list() {
  setup
  run_script generate-inventory.sh test:24.04 24.04
  assert_status 0
  out="$CASE/inventory/ubuntu-24.04.txt"
  local apt heading at
  apt=$(line_of '## apt packages')
  for heading in '## toolcache' '## node on PATH' '## docker' '## git' '## yq' '## other tools'; do
    at=$(line_of "$heading")
    if [[ -z "$at" || "$at" -ge "$apt" ]]; then
      fail "'$heading' should come before '## apt packages' (line ${at:-none} vs $apt)"
    fi
  done
}

test_lists_the_node_on_path_and_other_tools() {
  setup
  run_script generate-inventory.sh test:24.04 24.04
  assert_status 0
  out="$CASE/inventory/ubuntu-24.04.txt"
  local want
  for want in 'node v24.21.0' 'npm 11.6.0' 'Python 3.12.3' 'pipx 1.4.3' 'gcc (Ubuntu 13.3.0) 13.3.0' 'jq-1.7'; do
    if ! grep -qxF "$want" "$out"; then
      fail "inventory lacks the line '$want'"
    fi
  done
}

run_tests
