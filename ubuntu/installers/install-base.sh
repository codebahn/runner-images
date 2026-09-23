#!/usr/bin/env bash
# Installs apt.extra packages from the toolset manifest and creates the hostedtoolcache dir.
# Usage: install-base.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-base.sh <toolset.json>}"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends jq
mapfile -t packages < <(jq -r '.apt.extra[]' "$TOOLSET")
apt-get install -y --no-install-recommends "${packages[@]}"
rm -rf /var/lib/apt/lists/*

mkdir -p /opt/hostedtoolcache
