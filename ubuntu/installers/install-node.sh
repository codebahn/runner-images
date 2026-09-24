#!/usr/bin/env bash
# Installs node versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/node/<version>/<arch>, verifying per-arch SHA256, and
# puts the default major version on PATH.
set -euo pipefail

TOOLSET="${1:?usage: install-node.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"
detect_arch

DEFAULT_MAJOR=$(jq -r '.node.default' "$TOOLSET")

while read -r version sha256; do
  tarball="/tmp/node-${version}.tar.gz"
  fetch_verified "https://nodejs.org/dist/v${version}/node-v${version}-linux-${ARCH}.tar.gz" "$sha256" "$tarball"
  install_toolcache_tarball node "$version" "$tarball"

  # The PATH node is a second copy under /usr/local, not a symlink into the
  # toolcache: act mounts a volume over /opt/hostedtoolcache, which would
  # leave a symlink dangling. Only bin, lib, include and share are unpacked.
  if [[ "$version" == "$DEFAULT_MAJOR".* ]]; then
    prefix="node-v${version}-linux-${ARCH}"
    tar -xzf "$tarball" --strip-components=1 --no-same-owner -C /usr/local \
      "$prefix/bin" "$prefix/lib" "$prefix/include" "$prefix/share"
  fi
  rm -f "$tarball"
done < <(toolcache_entries "$TOOLSET" node)
