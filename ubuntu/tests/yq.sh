#!/usr/bin/env bash
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: yq.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup

version=$(jq -r '.yq.version' "$TOOLSET")
check_output "yq $version on PATH" "*$version*" run 'yq --version'

exit "$FAILED"
