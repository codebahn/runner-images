#!/usr/bin/env bash
# Tests for check-drift.sh: toolcache version drift (both directions), apt
# drift against inventory, docker plugin drift, node.default drift, new
# Ubuntu releases, and error handling.
# shellcheck disable=SC2317  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

UPSTREAM_URL=https://raw.githubusercontent.com/actions/runner-images/main/images/ubuntu/toolsets/toolset-2404.json
GH_DIR_URL=https://api.github.com/repos/actions/runner-images/contents/images/ubuntu
DOCKERHUB_URL=https://hub.docker.com/v2/repositories/library/buildpack-deps/tags

setup() {
  new_case
  TOOLSET="$CASE/ubuntu/toolsets/ubuntu-24.04.json"
  cp "$FIXTURES/toolset-ubuntu-24.04.json" "$TOOLSET"
  cp "$FIXTURES/inventory-ubuntu-24.04.txt" "$CASE/inventory/ubuntu-24.04.txt"
  stub_url "$UPSTREAM_URL" "$FIXTURES/upstream-toolset-2404.json"
  stub_url "$GH_DIR_URL" "$FIXTURES/gh-ubuntu-dir.json"
}

test_no_drift_when_equal() {
  setup
  # Match upstream's node.default (22) so there is no drift at all.
  patch_json "$TOOLSET" '.node.default = "22"'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  assert_stdout ""
}

test_go_line_github_added() {
  setup
  # GitHub's upstream has 1.24 1.25 1.26; remove 1.26 from ours
  patch_json "$TOOLSET" 'del(.toolcache[] | select(.name=="go") | .versions[] | select(.version | startswith("1.26")))'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"GitHub tracks go 1.26 that we don't"* ]] || fail "missing go 1.26 drift line"
}

test_go_line_we_added() {
  setup
  # Add a go 1.27 line to ours; GitHub doesn't have it
  patch_json "$TOOLSET" '(.toolcache[] | select(.name=="go") | .versions) += [{"version": "1.27.0", "sha256": {"x64": "a", "arm64": "b"}}]'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"we track go 1.27 that GitHub dropped"* ]] || fail "missing go 1.27 dropped line"
}

test_apt_package_missing_from_inventory() {
  setup
  # Remove mercurial from the inventory
  sed -i '/^mercurial=/d' "$CASE/inventory/ubuntu-24.04.txt"
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"common_packages"*"mercurial"* ]] || fail "missing apt drift line for mercurial"
}

test_docker_plugin_drift() {
  setup
  # Remove compose from our toolset
  patch_json "$TOOLSET" '(.docker.plugins) = [.docker.plugins[] | select(.cli != "compose")]'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"compose"* ]] || fail "missing docker plugin drift for compose"
}

test_node_default_differs() {
  setup
  # Upstream is 22, ours is 24; expect informational line
  run_script check-drift.sh "$TOOLSET"
  # Both fixtures agree on different defaults (upstream 22, ours 24)
  assert_status 0
  [[ "$STDOUT" == *"node.default"* ]] || fail "missing node.default drift line"
}

test_missing_inventory_exits_1() {
  setup
  rm "$CASE/inventory/ubuntu-24.04.txt"
  run_script check-drift.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "inventory"
}

test_failed_upstream_fetch_exits_1() {
  setup
  stub_url "$UPSTREAM_URL" /dev/null fail
  run_script check-drift.sh "$TOOLSET"
  assert_status 1
}

run_tests
