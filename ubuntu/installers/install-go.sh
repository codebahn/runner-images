#!/usr/bin/env bash
# Installs go versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/go/<version>/<arch>, verifying per-arch SHA256.
set -euo pipefail

TOOLSET="${1:?usage: install-go.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"
detect_arch

jq -c --arg arch "$ARCH" '.toolcache[] | select(.name=="go") | .versions[] | {version, sha256: .sha256[$arch]}' "$TOOLSET" |
while IFS= read -r entry; do
  version=$(jq -r '.version' <<<"$entry")
  sha256=$(jq -r '.sha256' <<<"$entry")
  install_toolcache_tarball "go" "$version" "https://go.dev/dl/go${version}.linux-${GOARCH}.tar.gz" "$sha256"
done
