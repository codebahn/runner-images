#!/usr/bin/env bash
# Validates install-git.sh: git + git-lfs installed, safe.directory '*' set, system LFS hooks configured.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: git.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup

check "git installed" run 'git --version'
check "git-lfs installed" run 'git lfs version'
check "git safe.directory '*' set system-wide" run "git config --system --get-all safe.directory | grep -qx '\*'"
check "git-lfs system hooks configured" run 'git config --system --get filter.lfs.smudge'

exit "$FAILED"
