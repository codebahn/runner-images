#!/usr/bin/env bash
# Validates install-docker.sh: docker CLI and docker.plugins from the toolset installed.
set -uo pipefail

IMAGE="${1:?usage: docker.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
setup

check "docker CLI installed" run 'docker --version'

while IFS= read -r plugin; do
  case "$plugin" in
    buildx) check "docker plugin 'buildx' installed" run 'docker buildx version' ;;
    compose-v2) check "docker plugin 'compose-v2' installed" run 'docker compose version' ;;
    *) fail "unknown docker plugin '$plugin' in toolset" ;;
  esac
done < <(jq -r '.docker.plugins[]' "$TOOLSET")

exit "$FAILED"
