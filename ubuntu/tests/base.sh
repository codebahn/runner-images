#!/usr/bin/env bash
# Validates install-base.sh: apt.extra packages installed, hostedtoolcache dir created.
set -uo pipefail

IMAGE="${1:?usage: base.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image
resolve_toolset

while IFS= read -r pkg; do
  if run "dpkg -s '$pkg'" >/dev/null 2>&1; then
    pass "apt package '$pkg' installed"
  else
    fail "apt package '$pkg' installed"
  fi
done < <(jq -r '.apt.extra[]' "$TOOLSET")

if run 'test -d /opt/hostedtoolcache' 2>/dev/null; then
  pass "/opt/hostedtoolcache directory exists"
else
  fail "/opt/hostedtoolcache directory exists"
fi

exit "$FAILED"
