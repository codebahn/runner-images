#!/usr/bin/env bash
# Tests for bump-versions.sh against stubbed manifests: patch bumps stay
# within the tracked go minor / node major, checksums come from go.dev and
# nodejs.org, and every surprise is a hard failure.
# shellcheck disable=SC2317  # test_* functions are invoked by name from run_tests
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
# 26, which a correct bump must ignore.
setup() {
  new_case
  TOOLSET="$CASE/ubuntu/toolsets/ubuntu-24.04.json"
  cp "$FIXTURES/toolset-ubuntu-24.04.json" "$TOOLSET"
  stub_url "$GO_MANIFEST_URL" "$FIXTURES/go-versions-manifest.json"
  stub_url "$NODE_MANIFEST_URL" "$FIXTURES/node-versions-manifest.json"
  stub_url "$GO_DL_URL" "$FIXTURES/go-dl.json"
  stub_url "$NODE_SHASUMS_URL" "$FIXTURES/node-shasums-24.21.0.txt"
}

# set_version <tool> <from> <to>: rewrites one tracked version in the toolset.
set_version() {
  patch_json "$TOOLSET" "(.toolcache[] | select(.name==\"$1\") | .versions[] | select(.version==\"$2\")).version = \"$3\""
}

# The fixture holds the real checksums for the versions the stubs resolve
# to, so a correct bump brings the toolset back to exactly the fixture.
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

# assert_tracks <tool> <version>: the toolset still lists that version.
assert_tracks() {
  if ! jq -e --arg t "$1" --arg v "$2" 'any(.toolcache[] | select(.name==$t) | .versions[]; .version==$v)' "$TOOLSET" >/dev/null; then
    fail "toolset no longer tracks $1 $2"
  fi
}

# Resolved versions end up in URLs, JSON and filesystem paths, so anything
# but a plain X.Y.Z in the tracked line is fatal.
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
  # Both arches present so awk finds them; the x64 hash is too short.
  printf 'deadbeef  node-v24.21.0-linux-x64.tar.gz\n724282c3b43aec998aa9527380465b45d229e021b58035f5f4f63095eabfe5d5  node-v24.21.0-linux-arm64.tar.gz\n' > "$CASE/shasums.txt"
  stub_url "$NODE_SHASUMS_URL" "$CASE/shasums.txt"
  run_script bump-versions.sh "$TOOLSET"
  assert_status 1
  assert_stderr_has "malformed checksum for node 24.21.0 linux-x64: deadbeef"
  assert_tracks node 24.20.0
}

run_tests
