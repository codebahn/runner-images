#!/usr/bin/env bash
# Installs go versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/go/<version>/<arch>, verifying per-arch SHA256.
# Usage: install-go.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-go.sh <toolset.json>}"

case "$(uname -m)" in
  x86_64) ARCH=x64; GOARCH=amd64 ;;
  aarch64) ARCH=arm64; GOARCH=arm64 ;;
  *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

jq -c --arg arch "$ARCH" '.toolcache[] | select(.name=="go") | .versions[] | {version, sha256: .sha256[$arch]}' "$TOOLSET" |
while IFS= read -r entry; do
  version=$(jq -r '.version' <<<"$entry")
  sha256=$(jq -r '.sha256' <<<"$entry")

  dest="/opt/hostedtoolcache/go/$version/$ARCH"
  tarball="/tmp/go-$version-$GOARCH.tar.gz"
  url="https://go.dev/dl/go${version}.linux-${GOARCH}.tar.gz"

  wget -q -O "$tarball" "$url"
  echo "$sha256  $tarball" | sha256sum -c -

  mkdir -p "$dest"
  tar -xzf "$tarball" --strip-components=1 -C "$dest"
  rm -f "$tarball"

  touch "${dest}.complete"
done
