# codebahn-runner-images

Ubuntu CI runner images for Codebahn, built to satisfy the act / forgejo-runner
toolcache contract (parity with GitHub's `ubuntu-24.04` / `ubuntu-26.04` hosted
runners for the toolset this repo covers).

## Image structure

Each OS variant lives under `ubuntu/`:

```
ubuntu/
  Dockerfile              # skeleton: FROM buildpack-deps, ENV, then one RUN per installer
  toolsets/
    ubuntu-24.04.json      # manifest: apt packages, docker plugins, toolcache versions, yq, ssh known_hosts
    ubuntu-26.04.json
  installers/
    lib.sh                  # shared helpers: detect_arch, fetch_verified, install_toolcache_tarball
    install-base.sh         # apt packages, /opt/hostedtoolcache dir
    install-docker.sh       # docker.io + plugins (read from toolset JSON)
    install-git.sh          # git, git-lfs, safe.directory '*', system hooks
    install-go.sh           # go toolcache versions
    install-node.sh         # node toolcache versions, default major copied to /usr/local
    install-yq.sh           # pinned yq binary
    install-ssh-keys.sh     # /etc/ssh/ssh_known_hosts, github.com pinned against api.github.com/meta
  tests/
    lib.sh                  # shared helpers: check/check_output, container lifecycle, toolcache_versions
    run-all.sh              # runs every test file, exits non-zero if any failed
    base.sh, docker.sh, git.sh, go.sh, node.sh, yq.sh, ssh-keys.sh  # per-installer tests
    contract.sh             # full act/forgejo-runner seam contract, run in CI before push
  scripts/
    generate-inventory.sh    # writes inventory/ubuntu-<version>.txt after build
    bump-versions.sh         # used by bump.yml: resolves versions, validates checksums
    check-drift.sh           # used by drift.yml: apt, docker, toolcache, node.default, new releases
    rolling-pr.sh            # used by bump.yml: updates the bot's own open PR or opens one
    drift-issue.sh           # used by drift.yml: updates, opens or closes the bot's own issue
    tests/                   # curl-stubbed tests for the scripts above
inventory/
  ubuntu-24.04.txt           # what the image holds: tool versions first, then every apt package; refreshed by bump PRs
  ubuntu-26.04.txt
```

Shared helpers live in `installers/lib.sh` (arch detection, download
verification, toolcache install) and `tests/lib.sh` (check/check_output
assertions, container lifecycle, toolset resolution). Each installer takes
the toolset JSON path as its argument and is idempotent against a fresh
`buildpack-deps` base; the Dockerfile chains them as separate `RUN` layers.

Tests run through `docker exec` into a `tail -f /dev/null` container (the
path act and forgejo-runner take), not `docker run` per assertion.

## Toolset schema

`ubuntu/toolsets/ubuntu-<version>.json`:

| Field | Meaning |
|---|---|
| `image_os` | Value written to the `ImageOS` env var (e.g. `ubuntu24`) |
| `codename` | Ubuntu codename for the `buildpack-deps` base tag |
| `apt.extra` | Extra apt packages installed by `install-base.sh` |
| `docker.plugins` | Array of `{cli, package}` objects installed by `install-docker.sh` |
| `toolcache` | List of `{name, versions: [{version, sha256: {x64, arm64}}]}` entries installed into `/opt/hostedtoolcache/<name>/<version>/<arch>` |
| `node.default` | Major version copied to `/usr/local` and available on `PATH` |
| `yq.version` / `yq.sha256` | Pinned yq release, verified per-arch |
| `ssh_known_hosts` | Per-host key list written to `/etc/ssh/ssh_known_hosts`; entries with `verify_url` are checked byte-for-byte against that API at build time (build fails on mismatch, no TOFU) |

## Build and test

```bash
docker buildx build \
  --build-arg UBUNTU_VERSION=24.04 --build-arg CODENAME=noble --build-arg IMAGE_OS=ubuntu24 \
  --load -t test:24.04 ubuntu/
bash ubuntu/tests/run-all.sh test:24.04
bash ubuntu/scripts/tests/run-all.sh
./lint.sh
```

`build.yml` runs the image build and tests for both `24.04` and `26.04`,
`linux/amd64`, on PRs and `workflow_dispatch`. Only a `workflow_dispatch`
of `main` pushes multi-arch images to GHCR; a dispatch of any other branch
builds and tests both architectures and pushes nothing. `lint.yml` runs shellcheck,
shfmt, hadolint and actionlint on PRs.

### Local act usage

```
act -P ubuntu-24.04=ghcr.io/codebahn/runner-images/ubuntu:24.04-beta
```

## Moving a workflow from 24.04 to 26.04

The 26.04 image follows Ubuntu 26.04, as GitHub's `ubuntu-latest` does (D013).
What tends to break:

- `apt-key` is gone. Write keys to `/etc/apt/keyrings` and use `signed-by`.
- Python is 3.14 (24.04: 3.12). Modules removed since then, such as `cgi`,
  no longer import.
- GCC is 15 and defaults to C23, which rejects some older C, such as
  `typedef int bool;`. Pass `-std=gnu17` to build it unchanged.
- Most coreutils (`ls`, `sort`, `date`, `stat`, `install`) are the Rust
  rewrite; `cp`, `mv` and `rm` stay GNU. Rare flags can differ.
- OpenSSL is 3.5 and OpenSSH is 10, which has no DSA keys.

`sudo` is classic sudo on both images.

## Tagging scheme

Each publish pushes two tags per Ubuntu version (D014):

| Tag | Moves | Use |
|---|---|---|
| `24.04-beta` | yes | The newest build. What a job's `container:` names. |
| `24.04-beta-20261207.57` | never | One build: the date and the workflow run number. |

No `latest` tag. The `-beta` suffix is the single `TAG_SUFFIX` env in
`build.yml`; clearing it at cutover produces `24.04` and `24.04-20261207.57`.

Inside a job, `$ImageVersion` holds the build (`20261207.57`), as on GitHub's
runners. On a pulled image, the `org.opencontainers.image.version` and
`org.opencontainers.image.revision` labels give the build and the commit it
was built from:

```bash
docker inspect --format '{{json .Config.Labels}}' ghcr.io/codebahn/runner-images/ubuntu:24.04-beta
```

This repo holds no Scaleway credentials. Codebahn's production registry is
filled by a mirror workflow in the Codebahn workspace repo, which copies a
GHCR tag by digest.

## Linting

`./lint.sh` runs all four linters. Install them locally:

```bash
# shellcheck: https://github.com/koalaman/shellcheck
# shfmt: go install mvdan.cc/sh/v3/cmd/shfmt@latest
# hadolint: https://github.com/hadolint/hadolint/releases
# actionlint: go install github.com/rhysd/actionlint/cmd/actionlint@latest
```

CI installs them in the `lint.yml` workflow.

## Adding a new tool

1. Add a `toolcache` entry (or a new top-level field, for a non-toolcache
   tool) to both `ubuntu/toolsets/ubuntu-24.04.json` and `ubuntu-26.04.json`,
   with real per-arch SHA256 checksums.
2. Write `ubuntu/installers/install-<tool>.sh`, taking the toolset JSON path
   as its only argument. Install into `/opt/hostedtoolcache/<tool>/<version>/<arch>`
   with a `.complete` marker if it is a toolcache entry.
3. Write `ubuntu/tests/<tool>.sh` and add the installer as a new `RUN` line
   in `ubuntu/Dockerfile`.
4. If the tool is part of the act/forgejo-runner seam contract, extend
   `ubuntu/tests/contract.sh` too.

## Weekly automation

- `bump.yml`: resolves the latest patch versions matching each toolset's
  version patterns from `actions/go-versions` / `actions/node-versions`,
  fetches official checksums (rejects malformed versions and checksums),
  builds and tests both variants on amd64 and arm64, regenerates the
  committed inventory, and opens one rolling `bump-toolcache` PR linking
  the passing run.
- `drift.yml`: diffs GitHub's hosted-runner toolset against ours (go/node
  versions, apt vital/common/cmd lists against the committed inventory,
  docker plugins, `node.default`), reports new Ubuntu releases with
  buildpack-deps tag availability, and maintains one rolling
  `upstream-drift` issue.

## Out of scope

- catthehacker `full` images and flavour images
- Windows and macOS images
- arm/v7
- Python, Ruby, PyPy, CodeQL toolcache entries
- GitHub Releases as a versioning mechanism
- Cutover work (mirror flip, old build removal, docs, `ubuntu-latest` flip)
