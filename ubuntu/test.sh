#!/usr/bin/env bash
# Verifies a runner image against the S6 image contract (actions/setup-*
# compatibility). Usage: ubuntu/test.sh <image-ref>
set -u

IMAGE="${1:?usage: test.sh <image-ref>}"

fail() {
	echo "FAIL: $1" >&2
	exit 1
}

run() {
	docker run --rm "$IMAGE" bash -c "$1"
}

# ImageOS must match ubuntu<major>, e.g. ubuntu24 for 24.04.
image_os="$(run 'echo "$ImageOS"')"
[ -n "$image_os" ] || fail "ImageOS is not set"
case "$image_os" in
ubuntu*) ;;
*) fail "ImageOS='$image_os' does not match ubuntu<major>" ;;
esac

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
