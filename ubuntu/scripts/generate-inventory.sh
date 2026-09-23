#!/usr/bin/env bash
# Generates a package/version inventory from a built runner image.
# Usage: generate-inventory.sh <image:tag> <ubuntu-version>
set -euo pipefail

IMAGE="${1:?usage: generate-inventory.sh <image:tag> <ubuntu-version>}"
UBUNTU_VERSION="${2:?usage: generate-inventory.sh <image:tag> <ubuntu-version>}"

OUT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/inventory"
OUT_FILE="$OUT_DIR/ubuntu-${UBUNTU_VERSION}.txt"
mkdir -p "$OUT_DIR"

run() { docker run --rm "$IMAGE" bash -c "$1"; }

{
  echo "# Inventory: $IMAGE"
  echo "# Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo
  echo "## OS"
  run 'cat /etc/os-release | grep -E "^(NAME|VERSION)="'
  echo
  echo "## apt packages"
  run 'dpkg-query -W' | awk '{print $1"="$2}' | sort
  echo
  echo "## toolcache"
  run 'find /opt/hostedtoolcache -mindepth 2 -maxdepth 2 -type d | sort'
  echo
  echo "## docker"
  run 'docker --version'
  run 'docker buildx version'
  run 'docker compose version'
  echo
  echo "## git"
  run 'git --version'
  run 'git lfs version'
  echo
  echo "## yq"
  run 'yq --version'
} > "$OUT_FILE"

echo "Wrote $OUT_FILE"
