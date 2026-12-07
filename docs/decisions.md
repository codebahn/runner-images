# Decisions

Append-only. Comments in this repo cite these by number.

## D001: The image is a drop-in for catthehacker's `act` image

The contract is what act and forgejo-runner rely on, and `ubuntu/tests/contract.sh` is the one list of it. Both reach the image through `docker exec` and ignore the entrypoint, so everything a job needs is plain image `ENV`: `AGENT_TOOLSDIRECTORY`, `RUNNER_TOOL_CACHE`, `ImageOS`, `USER`, `RUNNER_USER` and `DEBIAN_FRONTEND=noninteractive`. The tests take the same path: one container per test file, every assertion through `docker exec`.

catthehacker's own names for the same facts (`IMAGE_OS`, `RUN_TOOL_CACHE`, `TOOLCACHE`, `LSB_RELEASE`, `LSB_OS_VERSION`, `DEPLOYMENT_BASEPATH`) are set too, because scripts written against its image read them. (Amended 2026-12-07: these and the `ssh.dev.azure.com` host key were first dropped, then restored; each costs nothing and its absence breaks a job that relied on it.)

Dropped on purpose: `ACT_TOOLSDIRECTORY`, Node 20, the git PPA, packagecloud git-lfs, `/opt/acttoolcache`, `unminimize`, `sq`, `gnupg-agent`, `sshd`, arm/v7.

(Amended 2026-12-07: the `packages.microsoft.com` apt source is dropped on purpose too. A job that needs `msodbcsql18` or `powershell` adds the source itself, as on any plain Ubuntu. .NET does not come from that source; `actions/setup-dotnet` downloads it and needs only ICU, which the toolset lists as `libicu-dev` because 26.04's `buildpack-deps` no longer pulls it in.)

## D002: `buildpack-deps` base, one installer per component

The base is `buildpack-deps:<codename>`, which brings the compilers and dev headers catthehacker's image has. Each component has one bash installer, and the Dockerfile runs each as its own `RUN` so each is its own cached layer. hadolint's DL3059 (consecutive `RUN`) is switched off for that reason.

## D003: One toolset manifest per Ubuntu version

`ubuntu/toolsets/ubuntu-<version>.json` is the only place versions, packages and keys are listed. Installers, tests and scripts all read it with `jq`, so `jq` is installed before anything else.

## D004: Exact pins, verified downloads

Every downloaded tool is pinned to an exact version with a SHA256 per architecture, and nothing is unpacked from a file that fails its checksum. The bump script takes version numbers from the `actions/go-versions` and `actions/node-versions` manifests, for parity with GitHub's runners, but takes checksums from go.dev and nodejs.org. A malformed version or checksum fails the run; nothing is skipped, because resolved versions end up in URLs, JSON and paths.

## D005: Toolcache layout and the node on PATH

Tools live at `/opt/hostedtoolcache/<tool>/<version>/<arch>` with a sibling `<arch>.complete` marker, where `actions/toolkit` looks. The arch keys are `x64` and `arm64`: the same key names the directory and selects the checksum. act runs every JavaScript action with the image's `node` on PATH, and mounts a volume over `/opt/hostedtoolcache`. So the PATH node is a second copy of the default major under `/usr/local`, not a symlink into the toolcache.

## D006: Docker from Ubuntu's archive

The image ships `docker.io` with `docker-buildx` and `docker-compose-v2`, not Docker CE or moby. The drift check skips GitHub's `docker.components` because the package names do not compare.

## D007: SSH host keys are pinned and verified

Keys are listed in the toolset. A host with a `verify_url` must match a live fetch of that API byte for byte at build time; the build fails on a mismatch. There is no `ssh-keyscan` trust on first use.

## D008: Publishing is manual, to GHCR only

Only a `workflow_dispatch` of `build.yml` on `main` publishes; a dispatch of another branch builds and tests without pushing. Tags are the plain `:<version>` and `:<version>-YYYYMMDD.N` (D014). There is no `latest`. The OCI source label links the package to this repo. This repo holds no Scaleway credentials: Codebahn's production registry is filled by a mirror workflow in the Codebahn workspace repo.

(Amended 2026-12-07: tags carried a `-beta` suffix until this date. The suffix is gone and the existing `-beta` tags stay, no longer updated. Publishing a tag here does not change what Codebahn's runners use: that happens when the Codebahn workspace pins a new digest for its runner VMs.)

## D009: Weekly bump as one rolling pull request

`bump.yml` moves each tracked Go minor and Node major to its latest patch and never adds or drops a line. It builds and tests the bumped manifests itself, on amd64 and arm64, because a pull request opened with `GITHUB_TOKEN` gets no CI. The same run rebuilds on the current base image and regenerates the committed inventory. The workflow owns the `bump-toolcache` branch and force-pushes it, so there is one open proposal at a time. The rolling pull request is the open one from this repo's own branch; a pull request from a fork branch of the same name is never adopted. A pin that is ahead of the manifest is left alone, never moved back.

## D010: Weekly drift report against GitHub's hosted runners

`drift.yml` diffs GitHub's toolset against ours (Go and Node lines, apt lists against the committed inventory, Docker plugins, `node.default`) and reports new Ubuntu releases. It keeps one rolling `upstream-drift` issue. Only an issue opened by the workflow's own token counts as that issue. A failed fetch or a missing inventory is an error, not an empty report. `node.default` differs on purpose (D005) and is reported for information.

## D011: Local checks are the CI checks

`lint.sh` is exactly what `lint.yml` runs, and `.claude/check` mirrors the pull request path of `build.yml`. Linters are installed pinned, so a runner image update cannot change the result: shfmt and actionlint as Go modules through the Go checksum database, shellcheck and hadolint as release binaries by SHA256. (Amended 2026-12-07: shellcheck used to come from the runner image.)

## D012: Script tests never touch the network or the repo

The tests under `ubuntu/scripts/tests` stub `curl` and `docker` with fixtures, and an unregistered URL fails the test. Each case runs in a scratch tree that mirrors the repo layout, so a script writes only inside it.

## D013: On 26.04 the image follows Ubuntu's platform, with two exceptions

GitHub's `ubuntu-latest` is 26.04 since November 2026, so the 26.04 image keeps what Ubuntu 26.04 changed and a workflow written for GitHub behaves the same here: Rust coreutils (`ls`, `sort`, `date` and most others are uutils; `cp`, `mv` and `rm` stay GNU), no `apt-key`, Python 3.14, GCC 15 with C23 as the default, OpenSSL 3.5.

Two exceptions, each with a check in `ubuntu/tests/base.sh`:

- `sudo` is classic sudo, not sudo-rs, which rejects flags workflows use (`sudo -E`). Installing the `sudo` package on a base without sudo-rs gives the classic one; the check catches a base image that changes that.
- `libjitterentropy3-dev` is installed. Ubuntu's `libcrypto.pc` names `libjitterentropy.a` for static links and `libssl-dev` does not ship it (Launchpad bug 2158026), so anything linking OpenSSL statically fails without it. GitHub's image carries the same fix.

## D014: Builds are versioned by date and run number

A published build is `YYYYMMDD.N`: the UTC date and the run number of the `build.yml` run that pushed it. Semantic versions would not fit, because two builds of one commit a week apart hold different Ubuntu packages. GitHub's runner images and catthehacker's are dated for the same reason.

Each publish pushes a moving tag (`24.04`) and a fixed one (`24.04-YYYYMMDD.N`). The run number keeps a second publish on the same day from overwriting the first. Production pins a digest; the fixed tag is the name people use for that digest.

The image carries its version as `ImageVersion` in the environment, as GitHub's runners do, and as the `org.opencontainers.image.version` label. The `org.opencontainers.image.revision` label holds the commit. Every build step in a run gets the same two values, so the image that was tested is the image that is pushed. They are set at the end of the Dockerfile so they invalidate no cached layer. A local or pull request build is version `dev`.
