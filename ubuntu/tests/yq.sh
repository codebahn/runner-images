#!/usr/bin/env bash
# Validates install-yq.sh: yq installed at the toolset's pinned version on PATH.
set -uo pipefail

IMAGE="${1:?usage: yq.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset

version=$(jq -r '.yq.version' "$TOOLSET")

if yq_version=$(run 'yq --version' 2>/dev/null) && [[ "$yq_version" == *"$version"* ]]; then
  pass "yq $version on PATH ($yq_version)"
else
  fail "yq $version on PATH"
fi

exit "$FAILED"
