#!/usr/bin/env bash
# Validates install-yq.sh: yq installed at the toolset's pinned version on PATH.
set -uo pipefail

IMAGE="${1:?usage: yq.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
setup

version=$(jq -r '.yq.version' "$TOOLSET")
check_output "yq $version on PATH" "*$version*" run 'yq --version'

exit "$FAILED"
