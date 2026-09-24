#!/usr/bin/env bash
# Installs node versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/node/<version>/<arch>, verifying per-arch SHA256, and
# symlinks the default major version onto PATH.
set -euo pipefail

TOOLSET="${1:?usage: install-node.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"
detect_arch

DEFAULT_MAJOR=$(jq -r '.node.default' "$TOOLSET")

jq -c --arg arch "$ARCH" '.toolcache[] | select(.name=="node") | .versions[] | {version, sha256: .sha256[$arch]}' "$TOOLSET" |
while IFS= read -r entry; do
  version=$(jq -r '.version' <<<"$entry")
  sha256=$(jq -r '.sha256' <<<"$entry")
  install_toolcache_tarball "node" "$version" "https://nodejs.org/dist/v${version}/node-v${version}-linux-${ARCH}.tar.gz" "$sha256"

  if [[ "$version" == "$DEFAULT_MAJOR".* ]]; then
    dest="/opt/hostedtoolcache/node/$version/$ARCH"
    for bin in "$dest"/bin/*; do
      ln -sf "$bin" "/usr/local/bin/$(basename "$bin")"
    done
  fi
done
