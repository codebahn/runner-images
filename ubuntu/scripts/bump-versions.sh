#!/usr/bin/env bash
# Bumps go/node versions in toolset JSON files to the latest patch release
# for each major.minor (go) / major (node) already tracked. Version
# discovery uses the actions/go-versions and actions/node-versions
# manifests (parity with GitHub-hosted runners); checksums are fetched
# independently from official upstream (go.dev, nodejs.org), not trusted
# from the manifests.
# Usage: bump-versions.sh <toolset.json> [<toolset.json> ...]
set -euo pipefail

GO_MANIFEST=$(curl -fsSL "https://raw.githubusercontent.com/actions/go-versions/main/versions-manifest.json")
NODE_MANIFEST=$(curl -fsSL "https://raw.githubusercontent.com/actions/node-versions/main/versions-manifest.json")
GO_DL=$(curl -fsSL "https://go.dev/dl/?mode=json&include=all")

bump_go_version() {
  local toolset="$1" current="$2" mm latest x64 arm64 tmp

  mm=$(cut -d. -f1,2 <<<"$current")
  latest=$(jq -r --arg mm "$mm" '
    [.[] | select(.stable==true) | select(.version | startswith($mm + "."))]
    | sort_by(.version | split(".") | map(tonumber)) | last | .version // empty
  ' <<<"$GO_MANIFEST")
  [[ -z "$latest" || "$latest" == "$current" ]] && return 0

  x64=$(jq -r --arg v "go$latest" '.[] | select(.version==$v) | .files[] | select(.os=="linux" and .arch=="amd64") | .sha256' <<<"$GO_DL")
  arm64=$(jq -r --arg v "go$latest" '.[] | select(.version==$v) | .files[] | select(.os=="linux" and .arch=="arm64") | .sha256' <<<"$GO_DL")
  if [[ -z "$x64" || -z "$arm64" ]]; then
    echo "no official checksum for go $latest, skipping" >&2
    return 0
  fi

  tmp=$(mktemp)
  jq --arg old "$current" --arg new "$latest" --arg x64 "$x64" --arg arm64 "$arm64" '
    (.toolcache[] | select(.name=="go") | .versions[] | select(.version==$old)) |=
      {version: $new, sha256: {x64: $x64, arm64: $arm64}}
  ' "$toolset" > "$tmp"
  mv "$tmp" "$toolset"
  echo "go $current -> $latest ($toolset)"
}

bump_node_version() {
  local toolset="$1" current="$2" major latest x64 arm64 shasums tmp

  major=$(cut -d. -f1 <<<"$current")
  latest=$(jq -r --arg major "$major" '
    [.[] | select(.stable==true) | select(.version | startswith($major + "."))]
    | sort_by(.version | split(".") | map(tonumber)) | last | .version // empty
  ' <<<"$NODE_MANIFEST")
  [[ -z "$latest" || "$latest" == "$current" ]] && return 0

  shasums=$(curl -fsSL "https://nodejs.org/dist/v${latest}/SHASUMS256.txt")
  x64=$(awk -v f="node-v${latest}-linux-x64.tar.gz" '$2==f {print $1}' <<<"$shasums")
  arm64=$(awk -v f="node-v${latest}-linux-arm64.tar.gz" '$2==f {print $1}' <<<"$shasums")
  if [[ -z "$x64" || -z "$arm64" ]]; then
    echo "no official checksum for node $latest, skipping" >&2
    return 0
  fi

  tmp=$(mktemp)
  jq --arg old "$current" --arg new "$latest" --arg x64 "$x64" --arg arm64 "$arm64" '
    (.toolcache[] | select(.name=="node") | .versions[] | select(.version==$old)) |=
      {version: $new, sha256: {x64: $x64, arm64: $arm64}}
  ' "$toolset" > "$tmp"
  mv "$tmp" "$toolset"
  echo "node $current -> $latest ($toolset)"
}

for toolset in "$@"; do
  for current in $(jq -r '.toolcache[] | select(.name=="go") | .versions[].version' "$toolset"); do
    bump_go_version "$toolset" "$current"
  done
  for current in $(jq -r '.toolcache[] | select(.name=="node") | .versions[].version' "$toolset"); do
    bump_node_version "$toolset" "$current"
  done
done
