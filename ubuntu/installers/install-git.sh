#!/usr/bin/env bash
# Installs git and git-lfs, sets safe.directory '*' and system LFS hooks.
set -euo pipefail

: "${1:?usage: install-git.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"

apt_install git git-lfs

git config --system --add safe.directory '*'
git lfs install --system
