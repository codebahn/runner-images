#!/usr/bin/env bash
# Tests for bump-versions.sh against stubbed manifests: patch bumps stay
# within the tracked go minor / node major, checksums come from go.dev and
# nodejs.org, and every surprise is a hard failure (D009).
# shellcheck disable=SC2317,SC2329  # test_* functions are invoked by name from run_tests
set -euo pipefail

# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

GO_MANIFEST_URL=https://raw.githubusercontent.com/actions/go-versions/main/versions-manifest.json
NODE_MANIFEST_URL=https://raw.githubusercontent.com/actions/node-versions/main/versions-manifest.json
GO_DL_URL='https://go.dev/dl/?mode=json&include=all'
NODE_SHASUMS_URL=https://nodejs.org/dist/v24.21.0/SHASUMS256.txt

# A toolset that is current against the stubbed manifests; tests wind one
# version back to provoke a bump. The manifests also carry go 1.27 and node
# 26, which a correct bump must ignore (D009).
setup() {
  new_case
  TOOLSET="$CASE/ubuntu/toolsets/ubuntu-24.04.json"
  cp "$FIXTURES/toolset-ubuntu-24.04.json" "$TOOLSET"
  stub_url "$GO_MANIFEST_URL" "$FIXTURES/go-versions-manifest.json"
  stub_url "$NODE_MANIFEST_URL" "$FIXTURES/node-versions-manifest.json"
  stub_url "$GO_DL_URL" "$FIXTURES/go-dl.json"
  stub_url "$NODE_SHASUMS_URL" "$FIXTURES/node-shasums-24.21.0.txt"
}

set_version() { # <tool> <from> <to>: rewrites one tracked version in the toolset
  patch_json "$TOOLSET" "(.toolcache[] | select(.name==\"$1\") | .versions[] | select(.version==\"$2\")).version = \"$3\""
}

# The fixture holds the real checksums for the versions the stubs resolve
# to, so a correct bump brings the toolset back to exactly the fixture (D012).
assert_toolset_restored() {
  assert_eq "$(jq -S . "$TOOLSET")" "$(jq -S . "$FIXTURES/toolset-ubuntu-24.04.json")" "toolset matches the current fixture again"
}

test_bumps_go_patch_within_tracked_minor() {
  setup
  set_version go 1.26.8 1.26.7
  run_script bump-versions.sh "$TOOLSET"
  assert_status 0
  assert_stdout "go 1.26.7 -> 1.26.8 ($TOOLSET)"
  assert_toolset_restored
}

test_bumps_node_patch_within_tracked_major() {
  setup
  set_version node 24.21.0 24.20.0
  run_script bump-versions.sh "$TOOLSET"
  assert_status 0
  assert_stdout "node 24.20.0 -> 24.21.0 ($TOOLSET)"
  assert_toolset_restored
}

test_leaves_a_current_toolset_untouched() {
  setup
  run_script bump-versions.sh "$TOOLSET"
  assert_status 0
  assert_stdout ""
  if ! cmp -s "$TOOLSET" "$FIXTURES/toolset-ubuntu-24.04.json"; then
    fail "toolset was rewritten although nothing changed"
  fi
}

assert_tracks() { # <tool> <version>: the toolset still lists that version
  if ! jq -e --arg t "$1" --arg v "$2" 'any(.toolcache[] | select(.name==$t) | .versions[]; .version==$v)' "$TOOLSET" >/dev/null; then
    fail "toolset no longer tracks $1 $2"
  fi
}

# Resolved versions end up in URLs, JSON and filesystem paths, so anything
# but a plain X.Y.Z in the tracked line is fatal (D004).
test_rejects_malformed_manifest_versions() {
  local version
  for version in 1.26.9-rc1 '1.26.8/../x'; do
    setup
    jq --arg v "$version" '. + [{version: $v, stable: true, files: []}]' "$FIXTURES/go-versions-manifest.json" >"$CASE/go-versions-manifest.json"
    stub_url "$GO_MANIFEST_URL" "$CASE/go-versions-manifest.json"
    run_script bump-versions.sh "$TOOLSET"
    assert_status 1
    assert_stderr_has "malformed go version in manifest: $version"
    assert_tracks go 1.26.8
  done
}

test_rejects_malformed_go_checksum() {
  setup
  set_version go 1.26.8 1.26.7
  jq '(.[] | select(.version=="go1.26.8") | .files[] | select(.arch=="amd64")).sha256 = "deadbeef"' "$FIXTURES/go-dl.json" >"$CASE/go-dl.json"
  stub_url "$GO_DL_URL" "$CASE/go-dl.json"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "malformed checksum for go 1.26.8 linux-amd64: deadbeef"
  assert_tracks go 1.26.7
}

test_rejects_malformed_node_checksum() {
  setup
  set_version node 24.21.0 24.20.0
  printf 'deadbeef  node-v24.21.0-linux-x64.tar.gz\n724282c3b43aec998aa9527380465b45d229e021b58035f5f4f63095eabfe5d5  node-v24.21.0-linux-arm64.tar.gz\n' >"$CASE/shasums.txt"
  stub_url "$NODE_SHASUMS_URL" "$CASE/shasums.txt"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "malformed checksum for node 24.21.0 linux-x64: deadbeef"
  assert_tracks node 24.20.0
}

test_never_downgrades_a_pin_ahead_of_the_manifest() {
  setup
  set_version go 1.26.8 1.26.9
  set_version node 24.21.0 24.22.0
  run_script bump-versions.sh "$TOOLSET"
  assert_status 0
  assert_stdout ""
  assert_tracks go 1.26.9
  assert_tracks node 24.22.0
}

without_versions() { # <manifest fixture> <jq select>: a copy of the manifest lacking the matching entries
  jq "map(select($2 | not))" "$FIXTURES/$1" >"$CASE/$1"
}

test_fails_when_a_tracked_go_line_left_the_manifest() {
  setup
  without_versions go-versions-manifest.json '.version | startswith("1.26.")'
  stub_url "$GO_MANIFEST_URL" "$CASE/go-versions-manifest.json"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "go 1.26 no longer in actions/go-versions manifest"
}

test_fails_when_a_tracked_node_line_left_the_manifest() {
  setup
  without_versions node-versions-manifest.json '.version | startswith("24.")'
  stub_url "$NODE_MANIFEST_URL" "$CASE/node-versions-manifest.json"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "node 24 no longer in actions/node-versions manifest"
}

test_fails_without_an_official_go_checksum() {
  setup
  set_version go 1.26.8 1.26.7
  without_versions go-dl.json '.version == "go1.26.8"'
  stub_url "$GO_DL_URL" "$CASE/go-dl.json"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "no official checksum for go 1.26.8"
  assert_tracks go 1.26.7
}

test_fails_without_an_official_node_checksum() {
  setup
  set_version node 24.21.0 24.20.0
  printf '%064d  node-v24.21.0-linux-x64.tar.gz\n' 0 >"$CASE/shasums.txt"
  stub_url "$NODE_SHASUMS_URL" "$CASE/shasums.txt"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "no official checksum for node 24.21.0"
  assert_tracks node 24.20.0
}

test_rejects_malformed_node_manifest_versions() {
  setup
  jq '. + [{version: "24.22.0-rc.1", stable: true, files: []}]' "$FIXTURES/node-versions-manifest.json" >"$CASE/node-versions-manifest.json"
  stub_url "$NODE_MANIFEST_URL" "$CASE/node-versions-manifest.json"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "malformed node version in manifest: 24.22.0-rc.1"
  assert_tracks node 24.21.0
}

run_tests
