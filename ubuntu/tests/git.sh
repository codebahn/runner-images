#!/usr/bin/env bash
# Validates install-git.sh: git + git-lfs installed, safe.directory '*' set, system LFS hooks configured.
set -uo pipefail

IMAGE="${1:?usage: git.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
require_image

if run 'git --version' >/dev/null 2>&1; then
  pass "git installed"
else
  fail "git installed"
fi

if run 'git lfs version' >/dev/null 2>&1; then
  pass "git-lfs installed"
else
  fail "git-lfs installed"
fi

if run "git config --system --get-all safe.directory" 2>/dev/null | grep -qx '\*'; then
  pass "git safe.directory '*' set system-wide"
else
  fail "git safe.directory '*' set system-wide"
fi

if run "git config --system --get filter.lfs.smudge" >/dev/null 2>&1; then
  pass "git-lfs system hooks configured"
else
  fail "git-lfs system hooks configured"
fi

exit "$FAILED"
