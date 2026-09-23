#!/usr/bin/env bash
# Verifies a runner image against the S6 image contract (actions/setup-*
# compatibility). Usage: ubuntu/test.sh <image-ref>
set -u

IMAGE="${1:?usage: test.sh <image-ref>}"

fail() {
	echo "FAIL: $1" >&2
	exit 1
}

# act and forgejo-runner start the job container once and run every step with
# `docker exec`, which sees the image's ENV and nothing an ENTRYPOINT exports.
# Mirror that so the contract is checked on the path steps actually take.
CONTAINER="$(docker run -d --rm --entrypoint tail "$IMAGE" -f /dev/null)"
trap 'docker rm -f "$CONTAINER" >/dev/null 2>&1' EXIT

run() {
	docker exec "$CONTAINER" bash -c "$1"
}

# Derive expected ImageOS from the image tag (e.g. ":24.04" -> "ubuntu24").
tag="${IMAGE##*:}"
expected_major="${tag%%.*}"
expected_image_os="ubuntu${expected_major}"

# ImageOS must match the exact expected value, not just a loose prefix.
image_os="$(run 'echo "$ImageOS"')"
[ "$image_os" = "$expected_image_os" ] || fail "ImageOS='$image_os', want '$expected_image_os'"

# /etc/environment must carry ImageOS for act/act_runner, which source it
# instead of invoking the image's ENTRYPOINT.
env_image_os="$(run 'grep "^ImageOS=" /etc/environment | cut -d= -f2')"
[ "$env_image_os" = "$expected_image_os" ] || fail "/etc/environment ImageOS='$env_image_os', want '$expected_image_os'"

# Toolcache env vars.
agent_toolsdir="$(run 'echo "$AGENT_TOOLSDIRECTORY"')"
[ "$agent_toolsdir" = "/opt/hostedtoolcache" ] || fail "AGENT_TOOLSDIRECTORY='$agent_toolsdir', want /opt/hostedtoolcache"

runner_tool_cache="$(run 'echo "$RUNNER_TOOL_CACHE"')"
[ "$runner_tool_cache" = "/opt/hostedtoolcache" ] || fail "RUNNER_TOOL_CACHE='$runner_tool_cache', want /opt/hostedtoolcache"

# Baked Go toolcache versions.
for v in 1.25.10 1.26.3; do
	run "/opt/hostedtoolcache/go/${v}/x64/bin/go version" >/dev/null 2>&1 ||
		fail "go ${v} missing from /opt/hostedtoolcache/go/${v}/x64/bin/go"
done

# node on PATH.
run "node --version" >/dev/null 2>&1 || fail "node is not on PATH"

# Baked Node toolcache versions.
for v in 22.22.3 24.16.0 26.3.0; do
	run "/opt/hostedtoolcache/node/${v}/x64/bin/node --version" >/dev/null 2>&1 ||
		fail "node ${v} missing from /opt/hostedtoolcache/node/${v}/x64/bin/node"
done

run "docker --version" >/dev/null 2>&1 || fail "docker is not on PATH"
run "git lfs version" >/dev/null 2>&1 || fail "git lfs is not on PATH"
run "yq --version" >/dev/null 2>&1 || fail "yq is not on PATH"

echo "OK: $IMAGE satisfies the S6 image contract"
