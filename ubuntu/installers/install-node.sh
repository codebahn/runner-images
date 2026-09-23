#!/usr/bin/env bash
# Installs node versions from the toolset's toolcache manifest into
# /opt/hostedtoolcache/node/<version>/<arch>, verifying per-arch SHA256, and
# symlinks the default major version onto PATH.
# Usage: install-node.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-node.sh <toolset.json>}"

case "$(uname -m)" in
  x86_64) ARCH=x64 ;;
  aarch64) ARCH=arm64 ;;
  *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

DEFAULT_MAJOR=$(jq -r '.node.default' "$TOOLSET")

jq -c --arg arch "$ARCH" '.toolcache[] | select(.name=="node") | .versions[] | {version, sha256: .sha256[$arch]}' "$TOOLSET" |
while IFS= read -r entry; do
  version=$(jq -r '.version' <<<"$entry")
  sha256=$(jq -r '.sha256' <<<"$entry")

  dest="/opt/hostedtoolcache/node/$version/$ARCH"
  tarball="/tmp/node-$version-$ARCH.tar.gz"
  url="https://nodejs.org/dist/v${version}/node-v${version}-linux-${ARCH}.tar.gz"

  wget -q -O "$tarball" "$url"
  echo "$sha256  $tarball" | sha256sum -c -

  mkdir -p "$dest"
  tar -xzf "$tarball" --strip-components=1 -C "$dest"
  rm -f "$tarball"

  touch "${dest}.complete"

  if [[ "$version" == "$DEFAULT_MAJOR".* ]]; then
    for bin in "$dest"/bin/*; do
      ln -sf "$bin" "/usr/local/bin/$(basename "$bin")"
    done
  fi
done
