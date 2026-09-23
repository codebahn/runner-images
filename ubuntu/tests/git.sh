#!/usr/bin/env bash
# Validates install-git.sh: git + git-lfs installed, safe.directory '*' set, system LFS hooks configured.
# Usage: git.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: git.sh <image:tag>}"
FAILED=0

pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1"; FAILED=1; }

run() { docker run --rm "$IMAGE" bash -c "$1"; }

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  fail "image '$IMAGE' exists locally"
  echo "Build it first, e.g.: docker buildx build --load -t $IMAGE ubuntu/"
  exit 1
fi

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
