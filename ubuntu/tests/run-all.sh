#!/usr/bin/env bash
set -uo pipefail

IMAGE="${1:?usage: run-all.sh <image:tag>}"
TESTS_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
failed=0

for test in "$TESTS_DIR"/*.sh; do
  case "$(basename "$test")" in
    lib.sh | run-all.sh) continue ;;
  esac
  echo "--- $(basename "$test") ---"
  bash "$test" "$IMAGE" || failed=1
done

exit "$failed"
