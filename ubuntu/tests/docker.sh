#!/usr/bin/env bash
# Validates install-docker.sh: docker CLI and docker.plugins from the toolset installed.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: docker.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup

check "docker CLI installed" run 'docker --version'

while IFS= read -r cli; do
  case "$cli" in
    buildx) check "docker plugin 'buildx' installed" run 'docker buildx version' ;;
    compose) check "docker plugin 'compose' installed" run 'docker compose version' ;;
    *) fail "unknown docker plugin '$cli' in toolset" ;;
  esac
done < <(jq -r '.docker.plugins[].cli' "$TOOLSET")

exit "$FAILED"
