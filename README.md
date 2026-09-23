# Codebahn runner images

Codebahn is the private GitHub alternative: fast Git and CI for developers and teams. Your code is stored and served. Not scanned, not trained on, not tracked. Swedish company, EU-only infrastructure, every sub-processor EU-incorporated. Built on Forgejo, easy to leave.

This repo builds the Ubuntu job container images used by Codebahn's Forgejo Actions runners and by `nektos/act` for local job execution. Each image ships a GitHub-style toolcache layout (`AGENT_TOOLSDIRECTORY` / `RUNNER_TOOL_CACHE` at `/opt/hostedtoolcache`, `ImageOS` set per Ubuntu major) so `actions/setup-go`, `actions/setup-node`, and friends resolve baked versions offline instead of hitting an upstream CDN mid-build.

## Images

Published to GHCR as `ghcr.io/codebahn/runner-images/ubuntu`, built for Ubuntu 24.04 and 26.04, `linux/amd64` only.

## Tags

Each build publishes two tags:

- `:<version>`, e.g. `:24.04` (moves forward on every rebuild of that version)
- `:<version>-YYYYMMDD`, e.g. `:24.04-20260923` (immutable, pins a specific build)

There is no `:latest` tag; pick a version explicitly.

## What's baked

- Shim layer: `ca-certificates curl git git-lfs jq wget zip unzip xz-utils zstd gnupg sudo openssh-client python3 python3-pip docker.io`
- Go: 1.25.10, 1.26.3
- Node: 22.22.3, 24.16.0, 26.3.0 (newest baked version is the one on `PATH`)
- `yq`, pinned release binary, SHA256-verified
- Known `github.com` SSH host keys in `/etc/ssh/ssh_known_hosts`

All versions land under `/opt/hostedtoolcache/<tool>/<version>/x64`, matching the layout `actions/setup-*` expects.

## Building locally

`IMAGE_OS` is the `ImageOS` value `actions/setup-*` read; the build refuses a value that does not match the Ubuntu major.

```bash
docker build ubuntu --build-arg UBUNTU_VERSION=26.04 --build-arg IMAGE_OS=ubuntu26 -t runner-images/ubuntu:26.04
ubuntu/test.sh runner-images/ubuntu:26.04
```

## Updating pins

Regenerate the Go and Node version:sha256 pairs with:

```bash
# go
curl -fsSL 'https://go.dev/dl/?mode=json&include=all' \
  | jq -r '.[]|select(.stable).files[]|select(.os=="linux" and .arch=="amd64" and .kind=="archive")|"\(.version) \(.sha256)"'

# node
curl -fsSL https://nodejs.org/dist/latest-vNN.x/SHASUMS256.txt | grep -E 'linux-x64\.tar\.xz$'
```

`yq` bumps by updating `YQ_VERSION` and `YQ_SHA256` in `ubuntu/Dockerfile` from the `linux_amd64` asset on the [yq releases page](https://github.com/mikefarah/yq/releases).

## Prior art

Toolcache layout and job-image conventions follow [`catthehacker/docker_images`](https://github.com/catthehacker/docker_images) (MIT).
