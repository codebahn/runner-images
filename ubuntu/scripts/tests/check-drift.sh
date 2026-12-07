#!/usr/bin/env bash
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

UPSTREAM_URL=https://raw.githubusercontent.com/actions/runner-images/main/images/ubuntu/toolsets/toolset-2404.json
GH_DIR_URL=https://api.github.com/repos/actions/runner-images/contents/images/ubuntu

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
  patch_json "$TOOLSET" '.node.default = "22"'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  assert_stdout ""
}

test_go_line_github_added() {
  setup
  patch_json "$TOOLSET" 'del(.toolcache[] | select(.name=="go") | .versions[] | select(.version | startswith("1.26")))'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"GitHub tracks go 1.26 that we don't"* ]] || fail "missing go 1.26 drift line"
}

test_go_line_we_added() {
  setup
  patch_json "$TOOLSET" '(.toolcache[] | select(.name=="go") | .versions) += [{"version": "1.27.0", "sha256": {"x64": "a", "arm64": "b"}}]'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"we track go 1.27 that GitHub dropped"* ]] || fail "missing go 1.27 dropped line"
}

test_apt_package_missing_from_inventory() {
  setup
  sed -i '/^mercurial=/d' "$CASE/inventory/ubuntu-24.04.txt"
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"common_packages"*"mercurial"* ]] || fail "missing apt drift line for mercurial"
}

test_docker_plugin_drift() {
  setup
  patch_json "$TOOLSET" '(.docker.plugins) = [.docker.plugins[] | select(.cli != "compose")]'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"compose"* ]] || fail "missing docker plugin drift for compose"
}

test_node_default_differs() {
  setup
  run_script check-drift.sh "$TOOLSET"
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

test_our_extra_docker_plugin_is_reported() {
  setup
  patch_json "$TOOLSET" '.docker.plugins += [{"cli": "scout", "package": "docker-scout"}]'
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"we ship docker plugins scout that GitHub doesn't"* ]] || fail "missing line for our extra plugin"
}

with_github_release() { # <release>: the contents listing also carries that release's readme
  jq --arg n "Ubuntu$1-Readme.md" '. + [{name: $n, type: "file"}]' "$FIXTURES/gh-ubuntu-dir.json" >"$CASE/gh-ubuntu-dir.json"
  stub_url "$GH_DIR_URL" "$CASE/gh-ubuntu-dir.json"
}

test_new_github_release_is_reported_with_base_image_availability() {
  local status expected
  for status in 200:yes 404:no; do
    setup
    with_github_release 2604
    stub_url https://hub.docker.com/v2/repositories/library/buildpack-deps/tags/resolute /dev/null "${status%:*}"
    run_script check-drift.sh "$TOOLSET"
    assert_status 0
    expected="GitHub ships Ubuntu \`resolute\` (2604) that we don't track yet (buildpack-deps:resolute available: ${status#*:})"
    [[ "$STDOUT" == *"$expected"* ]] || fail "missing line: $expected"
  done
}

test_github_release_without_a_codename_mapping_is_reported() {
  setup
  with_github_release 2804
  run_script check-drift.sh "$TOOLSET"
  assert_status 0
  [[ "$STDOUT" == *"GitHub ships an Ubuntu release (2804) with no known codename mapping"* ]] || fail "missing line for the unmapped release"
}

test_failed_contents_listing_exits_1() {
  setup
  stub_url "$GH_DIR_URL" /dev/null fail
  run_script check-drift.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "failed to fetch GitHub runner-images contents listing"
}

run_tests
