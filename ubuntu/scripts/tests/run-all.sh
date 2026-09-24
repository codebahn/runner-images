#!/usr/bin/env bash
# Runs every script test file in this directory; exits non-zero if any failed.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

status=0
for test in ./*.sh; do
  case "$test" in
    ./lib.sh | ./run-all.sh) continue ;;
  esac
  echo "== $test"
  bash "$test" || status=1
done
exit "$status"
