#!/usr/bin/env bash
# Installs yq at the toolset's pinned version to /usr/local/bin/yq,
# verifying per-arch SHA256.
# Usage: install-yq.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-yq.sh <toolset.json>}"

case "$(uname -m)" in
  x86_64) ARCH=amd64 ;;
  aarch64) ARCH=arm64 ;;
  *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

version=$(jq -r '.yq.version' "$TOOLSET")
sha256=$(jq -r --arg arch "$ARCH" '.yq.sha256[$arch]' "$TOOLSET")

binary="/tmp/yq-$ARCH"
url="https://github.com/mikefarah/yq/releases/download/v${version}/yq_linux_${ARCH}"

wget -q -O "$binary" "$url"
echo "$sha256  $binary" | sha256sum -c -

install -m 0755 "$binary" /usr/local/bin/yq
rm -f "$binary"
