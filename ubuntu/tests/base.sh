#!/usr/bin/env bash
# Validates install-base.sh: apt.extra packages installed, python usable the
# way catthehacker's image left it, hostedtoolcache dir created.
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: base.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup

while IFS= read -r pkg; do
  check "apt package '$pkg' installed" run "dpkg -s '$pkg'"
done < <(jq -r '.apt.extra[]' "$TOOLSET")

check "python is python3" run 'python --version'
check "python3 -m venv works" run 'python3 -m venv /tmp/venv-check'
check "/opt/hostedtoolcache directory exists" run 'test -d /opt/hostedtoolcache'

exit "$FAILED"
