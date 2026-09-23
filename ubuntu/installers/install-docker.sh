#!/usr/bin/env bash
# Installs the docker CLI and docker.plugins from the toolset manifest.
# Usage: install-docker.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-docker.sh <toolset.json>}"

plugin_package() {
  case "$1" in
    buildx) echo "docker-buildx" ;;
    compose-v2) echo "docker-compose-v2" ;;
    *) echo "unknown docker plugin '$1' in toolset" >&2; exit 1 ;;
  esac
}

packages=(docker.io)
while IFS= read -r plugin; do
  packages+=("$(plugin_package "$plugin")")
done < <(jq -r '.docker.plugins[]' "$TOOLSET")

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends "${packages[@]}"
rm -rf /var/lib/apt/lists/*
