#!/usr/bin/env bash
# Validates the act/forgejo-runner seam contract against a built image. The
# per-installer tests cover each component; this file is the one list of
# what a runner relies on, so it stands alone (D001).
set -uo pipefail

# shellcheck disable=SC2034  # used by lib.sh helpers
IMAGE="${1:?usage: contract.sh <image:tag>}"
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
setup
detect_arch

# act runs every JS action with the image's node on PATH, and mounts a volume
# over /opt/hostedtoolcache, so that node must not resolve into the toolcache (D005)
default_major=$(jq -r '.node.default' "$TOOLSET")
check_output "node $default_major on PATH" "v$default_major.*" run 'node --version'
# shellcheck disable=SC2016  # single quotes are intentional: the case runs inside docker exec
check "PATH node lives outside the toolcache" run 'case "$(readlink -f "$(command -v node)")" in /opt/hostedtoolcache/*) exit 1 ;; esac'

for tool in go node; do
  check "toolcache $tool has .complete marker for $ARCH" run "compgen -G '/opt/hostedtoolcache/$tool/*/$ARCH.complete'"
done

# toolcache env vars, set as image ENV so docker exec sees them (D001)
for var in AGENT_TOOLSDIRECTORY RUNNER_TOOL_CACHE; do
  check_output "$var=/opt/hostedtoolcache" "/opt/hostedtoolcache" run "printf '%s' \"\$$var\""
done

image_os=$(jq -r '.image_os' "$TOOLSET")
# shellcheck disable=SC2016  # $ImageOS expands inside docker exec, not here
check_output "ImageOS matches toolset" "$image_os" run 'printf "%s" "$ImageOS"'

# catthehacker's names for the same facts: scripts written against its image
# read these instead of the names actions use (D001).
ubuntu_version=$(basename "$TOOLSET" .json)
ubuntu_version=${ubuntu_version#ubuntu-}
# shellcheck disable=SC2016  # the variables expand inside docker exec, not here
{
  check_output "IMAGE_OS matches toolset" "$image_os" run 'printf "%s" "$IMAGE_OS"'
  check_output "RUN_TOOL_CACHE=/opt/hostedtoolcache" "/opt/hostedtoolcache" run 'printf "%s" "$RUN_TOOL_CACHE"'
  check_output "TOOLCACHE=/opt/hostedtoolcache" "/opt/hostedtoolcache" run 'printf "%s" "$TOOLCACHE"'
  check_output "LSB_RELEASE=$ubuntu_version" "$ubuntu_version" run 'printf "%s" "$LSB_RELEASE"'
  check_output "LSB_OS_VERSION=${ubuntu_version/./}" "${ubuntu_version/./}" run 'printf "%s" "$LSB_OS_VERSION"'
  check_output "DEPLOYMENT_BASEPATH=/opt/runner" "/opt/runner" run 'printf "%s" "$DEPLOYMENT_BASEPATH"'
}

# catthehacker parity: workflows read these to learn who they run as (D001)
for var in USER RUNNER_USER; do
  check_output "$var=root" "root" run "printf '%s' \"\$$var\""
done

# apt must never prompt: a workflow's `apt-get install tzdata` would hang the
# job. catthehacker sets this as image ENV, so workflows rely on it unset (D001).
# shellcheck disable=SC2016  # $DEBIAN_FRONTEND expands inside docker exec, not here
check_output "DEBIAN_FRONTEND=noninteractive" "noninteractive" run 'printf "%s" "$DEBIAN_FRONTEND"'

# Which build a job ran on: GitHub's runners expose it as ImageVersion, and
# the labels trace a pulled image back to its commit (D014).
# shellcheck disable=SC2016  # $ImageVersion expands inside docker exec, not here
image_version=$(run 'printf "%s" "$ImageVersion"')
check "ImageVersion is set" test -n "$image_version"
check_output "OCI version label equals ImageVersion" "$image_version" \
  docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.version"}}' "$IMAGE"
check_output "OCI revision label is set" "?*" \
  docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$IMAGE"

# OCI labels link the package to this repo (GHCR visibility follows the repo) (D008)
check_output "OCI source label" "https://github.com/codebahn/runner-images" \
  docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "$IMAGE"
check_output "OCI licenses label" "MIT" \
  docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.licenses"}}' "$IMAGE"

check "docker buildx available" run 'docker buildx version'
check "docker compose available" run 'docker compose version'

check "git installed" run 'git --version'
check "git-lfs installed" run 'git lfs version'
check "git safe.directory '*' set system-wide" run "git config --system --get-all safe.directory | grep -qx '\*'"

known_hosts=$(run 'cat /etc/ssh/ssh_known_hosts' 2>/dev/null)
while IFS= read -r host; do
  check "ssh known_hosts contains $host" grep -qF "$host " <<<"$known_hosts"
done < <(jq -r '.ssh_known_hosts[].host' "$TOOLSET")

exit "$FAILED"
