#!/usr/bin/env bash
# Installs yq at the toolset's pinned version to /usr/local/bin/yq,
# verifying per-arch SHA256.
set -euo pipefail

TOOLSET="${1:?usage: install-yq.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"
detect_arch

version=$(jq -r '.yq.version' "$TOOLSET")
sha256=$(jq -r --arg arch "$ARCH" '.yq.sha256[$arch]' "$TOOLSET")

binary="/tmp/yq-${GOARCH}"
fetch_verified "https://github.com/mikefarah/yq/releases/download/v${version}/yq_linux_${GOARCH}" "$sha256" "$binary"

install -m 0755 "$binary" /usr/local/bin/yq
rm -f "$binary"
