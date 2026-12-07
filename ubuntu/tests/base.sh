#!/usr/bin/env bash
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
# 26.04's libcrypto.pc names a static library that libssl-dev does not ship (D013)
# shellcheck disable=SC2016  # single quotes are intentional: the substitution runs inside docker exec
check "a static link against libcrypto resolves" run 'echo "int main(void){return 0;}" >/tmp/static.c && gcc /tmp/static.c $(pkg-config --libs --static libcrypto) -o /tmp/static'
# sudo-rs, the 26.04 default, rejects flags workflows use; the image keeps classic sudo (D013)
check_output "sudo is classic sudo" 'Sudo version *' run 'sudo --version | head -1'
check "sudo -E is accepted" run 'sudo -E true'
check "/opt/hostedtoolcache directory exists" run 'test -d /opt/hostedtoolcache'

exit "$FAILED"
