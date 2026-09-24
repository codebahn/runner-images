#!/usr/bin/env bash
# Validates the act/forgejo-runner seam contract against a built image. The
# per-installer tests cover each component; this file is the one list of
# what a runner relies on, so it stands alone.
set -uo pipefail

IMAGE="${1:?usage: contract.sh <image:tag>}"
source "$(dirname "$0")/lib.sh"
setup
detect_arch

# act runs every JS action with the image's node on PATH
default_major=$(jq -r '.node.default' "$TOOLSET")
check_output "node $default_major on PATH" "v$default_major.*" run 'node --version'

# toolcache layout with .complete markers
for tool in go node; do
  check "toolcache $tool has .complete marker for $ARCH" run "compgen -G '/opt/hostedtoolcache/$tool/*/$ARCH.complete'"
done

# toolcache env vars, set as image ENV so docker exec sees them
for var in AGENT_TOOLSDIRECTORY RUNNER_TOOL_CACHE; do
  check_output "$var=/opt/hostedtoolcache" "/opt/hostedtoolcache" run "printf '%s' \"\$$var\""
done

image_os=$(jq -r '.image_os' "$TOOLSET")
check_output "ImageOS matches toolset" "$image_os" run 'printf "%s" "$ImageOS"'

# docker CLI with buildx + compose
check "docker buildx available" run 'docker buildx version'
check "docker compose available" run 'docker compose version'

# git + git-lfs with system hooks, safe.directory '*'
check "git installed" run 'git --version'
check "git-lfs installed" run 'git lfs version'
check "git safe.directory '*' set system-wide" run "git config --system --get-all safe.directory | grep -qx '\*'"

# ssh known_hosts for the forges a checkout may talk to
known_hosts=$(run 'cat /etc/ssh/ssh_known_hosts' 2> /dev/null)
while IFS= read -r host; do
  check "ssh known_hosts contains $host" grep -qF "$host " <<< "$known_hosts"
done < <(jq -r '.ssh_known_hosts[].host' "$TOOLSET")

exit "$FAILED"
