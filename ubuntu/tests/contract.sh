#!/usr/bin/env bash
# Validates the act/forgejo-runner seam contract against a built image.
# Usage: contract.sh <image:tag>
set -uo pipefail

IMAGE="${1:?usage: contract.sh <image:tag>}"
FAILED=0

pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1"; FAILED=1; }

run() { docker run --rm "$IMAGE" bash -c "$1"; }

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  fail "image '$IMAGE' exists locally"
  echo "Build it first, e.g.: docker buildx build --load -t $IMAGE ubuntu/"
  exit 1
fi

case "$(run 'uname -m')" in
  x86_64) ARCH=x64 ;;
  aarch64) ARCH=arm64 ;;
  *) fail "recognized architecture"; exit 1 ;;
esac

# node 24 on PATH
if node_version=$(run 'node --version' 2>/dev/null) && [[ "$node_version" == v24.* ]]; then
  pass "node 24 on PATH ($node_version)"
else
  fail "node 24 on PATH"
fi

# toolcache layout with .complete markers
for tool in go node; do
  if run "compgen -G '/opt/hostedtoolcache/$tool/*/$ARCH.complete' >/dev/null" 2>/dev/null; then
    pass "toolcache $tool has .complete marker for $ARCH"
  else
    fail "toolcache $tool has .complete marker for $ARCH"
  fi
done

# AGENT_TOOLSDIRECTORY / RUNNER_TOOL_CACHE env vars
for var in AGENT_TOOLSDIRECTORY RUNNER_TOOL_CACHE; do
  value=$(run "printf '%s' \"\$$var\"" 2>/dev/null)
  if [[ "$value" == "/opt/hostedtoolcache" ]]; then
    pass "$var=/opt/hostedtoolcache"
  else
    fail "$var=/opt/hostedtoolcache (got '$value')"
  fi
done

# ImageOS env var
image_os=$(run 'printf "%s" "$ImageOS"' 2>/dev/null)
if [[ -n "$image_os" ]]; then
  pass "ImageOS set (got '$image_os')"
else
  fail "ImageOS set"
fi

# docker CLI with buildx + compose
if run 'docker buildx version' >/dev/null 2>&1; then
  pass "docker buildx available"
else
  fail "docker buildx available"
fi
if run 'docker compose version' >/dev/null 2>&1; then
  pass "docker compose available"
else
  fail "docker compose available"
fi

# git + git-lfs with system hooks, safe.directory '*'
if run 'git --version' >/dev/null 2>&1; then
  pass "git installed"
else
  fail "git installed"
fi
if run 'git lfs version' >/dev/null 2>&1; then
  pass "git-lfs installed"
else
  fail "git-lfs installed"
fi
if run "git config --system --get-all safe.directory" 2>/dev/null | grep -qx '\*'; then
  pass "git safe.directory '*' set system-wide"
else
  fail "git safe.directory '*' set system-wide"
fi

# SSH known_hosts (github.com + codebahn.net)
known_hosts=$(run 'cat /etc/ssh/ssh_known_hosts 2>/dev/null' || true)
if echo "$known_hosts" | grep -q 'github\.com'; then
  pass "ssh known_hosts contains github.com"
else
  fail "ssh known_hosts contains github.com"
fi
if echo "$known_hosts" | grep -q 'codebahn\.net'; then
  pass "ssh known_hosts contains codebahn.net"
else
  fail "ssh known_hosts contains codebahn.net"
fi

exit "$FAILED"
