#!/usr/bin/env bash
set -euo pipefail

TOOLSET="${1:?usage: install-base.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"

# jq first: every installer, this one included, reads the manifest with it (D003).
apt_install jq
mapfile -t packages < <(jq -r '.apt.extra[]' "$TOOLSET")
apt_install "${packages[@]}"

mkdir -p /opt/hostedtoolcache
