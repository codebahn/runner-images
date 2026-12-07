#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?usage: generate-inventory.sh <image:tag> <ubuntu-version>}"
UBUNTU_VERSION="${2:?usage: generate-inventory.sh <image:tag> <ubuntu-version>}"

OUT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/inventory"
OUT_FILE="$OUT_DIR/ubuntu-${UBUNTU_VERSION}.txt"
mkdir -p "$OUT_DIR"

run() { docker run --rm "$IMAGE" bash -c "$1"; }

{
  echo "# Inventory: ubuntu-${UBUNTU_VERSION}"
  echo
  echo "## OS"
  run 'cat /etc/os-release | grep -E "^(NAME|VERSION)="'
  echo
  echo "## toolcache"
  run 'find /opt/hostedtoolcache -mindepth 2 -maxdepth 2 -type d | sort' | sed -e 's|^/opt/hostedtoolcache/||' -e 's|/| |'
  echo
  echo "## node on PATH"
  echo "node $(run 'node --version')"
  echo "npm $(run 'npm --version')"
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
  echo
  echo "## other tools"
  run 'python3 --version'
  echo "pipx $(run 'pipx --version')"
  run 'gcc --version | head -1'
  run 'jq --version'
  echo
  echo "## apt packages"
  run 'dpkg-query -W' | awk '{print $1"="$2}' | sort
} >"$OUT_FILE"

echo "Wrote $OUT_FILE"
