#!/usr/bin/env bash
set -euo pipefail

: "${1:?usage: install-git.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"

apt_install git git-lfs

git config --system --add safe.directory '*'
git lfs install --system
