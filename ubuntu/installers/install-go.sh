#!/usr/bin/env bash
# Installs go versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/go/<version>/<arch>, verifying per-arch SHA256.
set -euo pipefail

TOOLSET="${1:?usage: install-go.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"
detect_arch

while read -r version sha256; do
  tarball="/tmp/go-${version}.tar.gz"
  fetch_verified "https://go.dev/dl/go${version}.linux-${GOARCH}.tar.gz" "$sha256" "$tarball"
  install_toolcache_tarball go "$version" "$tarball"
  rm -f "$tarball"
done < <(toolcache_entries "$TOOLSET" go)
