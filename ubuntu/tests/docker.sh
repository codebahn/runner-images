#!/usr/bin/env bash
# Validates install-docker.sh: docker CLI and docker.plugins from the toolset installed.
set -uo pipefail

IMAGE="${1:?usage: docker.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset

if run 'docker --version' >/dev/null 2>&1; then
  pass "docker CLI installed"
else
  fail "docker CLI installed"
fi

while IFS= read -r plugin; do
  case "$plugin" in
    buildx)
      if run 'docker buildx version' >/dev/null 2>&1; then
        pass "docker plugin 'buildx' installed"
      else
        fail "docker plugin 'buildx' installed"
      fi
      ;;
    compose-v2)
      if run 'docker compose version' >/dev/null 2>&1; then
        pass "docker plugin 'compose-v2' installed"
      else
        fail "docker plugin 'compose-v2' installed"
      fi
      ;;
    *)
      fail "unknown docker plugin '$plugin' in toolset"
      ;;
  esac
done < <(jq -r '.docker.plugins[]' "$TOOLSET")

exit "$FAILED"
