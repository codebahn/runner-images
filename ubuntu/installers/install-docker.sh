#!/usr/bin/env bash
set -euo pipefail

TOOLSET="${1:?usage: install-docker.sh <toolset.json>}"
source "$(dirname "$0")/lib.sh"

mapfile -t plugins < <(jq -r '.docker.plugins[].package' "$TOOLSET")
apt_install docker.io "${plugins[@]}"
