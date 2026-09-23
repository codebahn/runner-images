#!/usr/bin/env bash
# Installs git and git-lfs, sets safe.directory '*' and system LFS hooks.
# Usage: install-git.sh <toolset.json>
set -euo pipefail

TOOLSET="${1:?usage: install-git.sh <toolset.json>}"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends git git-lfs
rm -rf /var/lib/apt/lists/*

git config --system --add safe.directory '*'
git lfs install --system
