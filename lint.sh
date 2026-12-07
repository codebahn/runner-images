#!/usr/bin/env bash
# Lints the shell scripts, the Dockerfile and the workflows. CI runs exactly
# this, so a green local run means a green lint job. shfmt reads .editorconfig (D011).
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

for tool in shellcheck shfmt hadolint actionlint; do
  if ! command -v "$tool" >/dev/null; then
    echo "lint: $tool is not installed (see README, Linting)" >&2
    exit 1
  fi
done

mapfile -t scripts < <(git ls-files '*.sh')

shellcheck --external-sources --source-path=SCRIPTDIR "${scripts[@]}"
shfmt --diff "${scripts[@]}"
hadolint ubuntu/Dockerfile
actionlint
echo "lint: ok"
