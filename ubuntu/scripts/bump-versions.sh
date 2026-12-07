#!/usr/bin/env bash
# Bumps go/node versions in toolset JSON files to the latest patch release
# for each major.minor (go) / major (node) already tracked. Version
# discovery uses the actions/go-versions and actions/node-versions
# manifests (parity with GitHub-hosted runners); checksums are fetched
# independently from official upstream (go.dev, nodejs.org), not trusted
# from the manifests (D004).
set -euo pipefail

VERSION_RE='^[0-9]+\.[0-9]+\.[0-9]+$'
SHA256_RE='^[0-9a-f]{64}$'

GO_MANIFEST=$(curl -fsSL "https://raw.githubusercontent.com/actions/go-versions/main/versions-manifest.json")
NODE_MANIFEST=$(curl -fsSL "https://raw.githubusercontent.com/actions/node-versions/main/versions-manifest.json")
GO_DL=$(curl -fsSL "https://go.dev/dl/?mode=json&include=all")

require_version() {
  local tool="$1" version="$2"
  if [[ ! "$version" =~ $VERSION_RE ]]; then
    echo "malformed $tool version in manifest: $version" >&2
    exit 1
  fi
}

require_checksum() {
  local tool="$1" version="$2" label="$3" value="$4"
  if [[ ! "$value" =~ $SHA256_RE ]]; then
    echo "malformed checksum for $tool $version $label: $value" >&2
    exit 1
  fi
}

is_newer() { # <candidate> <current>: a pin ahead of a lagging manifest is never moved back (D009)
  [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" == "$1" ]]
}

update_toolcache_version() {
  local toolset="$1" tool="$2" old="$3" new="$4" x64="$5" arm64="$6"
  local tmp
  tmp=$(mktemp)
  jq --arg tool "$tool" --arg old "$old" --arg new "$new" --arg x64 "$x64" --arg arm64 "$arm64" '
    (.toolcache[] | select(.name==$tool) | .versions[] | select(.version==$old)) |=
      {version: $new, sha256: {x64: $x64, arm64: $arm64}}
  ' "$toolset" >"$tmp"
  mv "$tmp" "$toolset"
  echo "$tool $old -> $new ($toolset)"
}

bump_go_version() {
  local toolset="$1" current="$2" mm latest x64 arm64

  mm=$(cut -d. -f1,2 <<<"$current")

  while IFS= read -r v; do
    require_version go "$v"
  done < <(jq -r --arg mm "$mm" '
    [.[] | select(.stable==true) | select(.version | startswith($mm + "."))]
    | .[].version' <<<"$GO_MANIFEST")

  latest=$(jq -r --arg mm "$mm" '
    [.[] | select(.stable==true) | select(.version | startswith($mm + "."))]
    | sort_by(.version | split(".") | map(tonumber)) | last | .version // empty
  ' <<<"$GO_MANIFEST")

  if [[ -z "$latest" ]]; then
    echo "go $mm no longer in actions/go-versions manifest" >&2
    exit 1
  fi
  is_newer "$latest" "$current" || return 0

  x64=$(jq -r --arg v "go$latest" '.[] | select(.version==$v) | .files[] | select(.os=="linux" and .arch=="amd64" and .kind=="archive") | .sha256' <<<"$GO_DL")
  arm64=$(jq -r --arg v "go$latest" '.[] | select(.version==$v) | .files[] | select(.os=="linux" and .arch=="arm64" and .kind=="archive") | .sha256' <<<"$GO_DL")
  if [[ -z "$x64" || -z "$arm64" ]]; then
    echo "no official checksum for go $latest" >&2
    exit 1
  fi
  require_checksum go "$latest" "linux-amd64" "$x64"
  require_checksum go "$latest" "linux-arm64" "$arm64"

  update_toolcache_version "$toolset" "go" "$current" "$latest" "$x64" "$arm64"
}

bump_node_version() {
  local toolset="$1" current="$2" major latest x64 arm64 shasums

  major=$(cut -d. -f1 <<<"$current")

  while IFS= read -r v; do
    require_version node "$v"
  done < <(jq -r --arg major "$major" '
    [.[] | select(.stable==true) | select(.version | startswith($major + "."))]
    | .[].version' <<<"$NODE_MANIFEST")

  latest=$(jq -r --arg major "$major" '
    [.[] | select(.stable==true) | select(.version | startswith($major + "."))]
    | sort_by(.version | split(".") | map(tonumber)) | last | .version // empty
  ' <<<"$NODE_MANIFEST")

  if [[ -z "$latest" ]]; then
    echo "node $major no longer in actions/node-versions manifest" >&2
    exit 1
  fi
  is_newer "$latest" "$current" || return 0

  shasums=$(curl -fsSL "https://nodejs.org/dist/v${latest}/SHASUMS256.txt")
  x64=$(awk -v f="node-v${latest}-linux-x64.tar.gz" '$2==f {print $1}' <<<"$shasums")
  arm64=$(awk -v f="node-v${latest}-linux-arm64.tar.gz" '$2==f {print $1}' <<<"$shasums")
  if [[ -z "$x64" || -z "$arm64" ]]; then
    echo "no official checksum for node $latest" >&2
    exit 1
  fi
  require_checksum node "$latest" "linux-x64" "$x64"
  require_checksum node "$latest" "linux-arm64" "$arm64"

  update_toolcache_version "$toolset" "node" "$current" "$latest" "$x64" "$arm64"
}

for toolset in "$@"; do
  for current in $(jq -r '.toolcache[] | select(.name=="go") | .versions[].version' "$toolset"); do
    bump_go_version "$toolset" "$current"
  done
  for current in $(jq -r '.toolcache[] | select(.name=="node") | .versions[].version' "$toolset"); do
    bump_node_version "$toolset" "$current"
  done
done
