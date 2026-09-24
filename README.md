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
    lib.sh                  # shared helpers: detect_arch, install_toolcache_tarball
    install-base.sh         # apt packages, /opt/hostedtoolcache dir
    install-docker.sh       # docker.io + buildx/compose plugins
    install-git.sh          # git, git-lfs, safe.directory '*', system hooks
    install-go.sh           # go toolcache versions
    install-node.sh         # node toolcache versions, symlinks default onto PATH
    install-yq.sh           # pinned yq binary
    install-ssh-keys.sh     # /etc/ssh/ssh_known_hosts, github.com pinned against api.github.com/meta
  tests/
    lib.sh                  # shared helpers: pass/fail, require_image, resolve_toolset, detect_arch
    base.sh, docker.sh, git.sh, go.sh, node.sh, yq.sh, ssh-keys.sh  # per-installer tests
    contract.sh             # full act/forgejo-runner seam contract, run in CI before push
  scripts/
    generate-inventory.sh    # writes inventory/ubuntu-<version>.txt after build
    bump-versions.sh         # used by bump.yml
    check-drift.sh           # used by drift.yml
```

Shared helpers live in `installers/lib.sh` (arch detection, toolcache
install) and `tests/lib.sh` (pass/fail, image guard, toolset resolution).
Each installer takes the toolset JSON path as its argument and is idempotent
against a fresh `buildpack-deps` base; the Dockerfile just chains them as
separate `RUN` layers.

## Toolset schema

`ubuntu/toolsets/ubuntu-<version>.json`:

| Field | Meaning |
|---|---|
| `image_os` | Value written to the `ImageOS` env var (e.g. `ubuntu24`) |
| `codename` | Ubuntu codename used for the `buildpack-deps` base tag and `CODENAME` build arg |
| `apt.extra` | Extra apt packages installed by `install-base.sh` |
| `docker.plugins` | Docker CLI plugins installed by `install-docker.sh` (`buildx`, `compose-v2`) |
| `toolcache` | List of `{name, versions: [{version, sha256: {x64, arm64}}]}` entries installed into `/opt/hostedtoolcache/<name>/<version>/<arch>` |
| `node.default` | Major version symlinked onto `PATH` by `install-node.sh` |
| `yq.version` / `yq.sha256` | Pinned yq release, verified per-arch |
| `ssh_known_hosts` | Per-host key list written to `/etc/ssh/ssh_known_hosts`; entries with `verify_url` are checked byte-for-byte against that API at build time (build fails on mismatch, no TOFU) |

## Build process

```
docker buildx build \
  --build-arg UBUNTU_VERSION=24.04 --build-arg CODENAME=noble --build-arg IMAGE_OS=ubuntu24 \
  --load -t test:24.04 ubuntu/
bash ubuntu/tests/contract.sh test:24.04
```

`build.yml` runs this for both `24.04` and `26.04`, `linux/amd64`, on
PRs, weekly schedule (base-image rebuild test), and `workflow_dispatch`.
Only `workflow_dispatch` pushes multi-arch images to GHCR and Scaleway.
Inventory is uploaded as a build artifact.

## Tagging scheme

- GHCR (`ghcr.io/codebahn/runner-images/ubuntu`): `<version>-beta` and
  `<version>-beta-YYYYMMDD`. No `latest` tag.
- Scaleway (`rg.fr-par.scw.cloud/codebahn-runner/ubuntu`), must match the
  fork's `RunnerOS.Tag`: same `-beta` tags as GHCR. The existing production
  tags (e.g. `24.04`) are left untouched until cutover. Both also get a
  `-YYYYMMDD` variant.

## Adding a new tool

1. Add a `toolcache` entry (or a new top-level field, for a non-toolcache
   tool) to both `ubuntu/toolsets/ubuntu-24.04.json` and `ubuntu-26.04.json`,
   with real per-arch SHA256 checksums.
2. Write `ubuntu/installers/install-<tool>.sh`, taking the toolset JSON path
   as its only argument. Install into `/opt/hostedtoolcache/<tool>/<version>/<arch>`
   with a `.complete` marker if it's a toolcache entry.
3. Write `ubuntu/tests/<tool>.sh` and add the installer as a new `RUN` line
   in `ubuntu/Dockerfile`.
4. If the tool is part of the act/forgejo-runner seam contract, extend
   `ubuntu/tests/contract.sh` too.

## Weekly automation

- `bump.yml`: resolves the latest patch versions matching each toolset's
  version patterns from `actions/go-versions` / `actions/node-versions`,
  updates the toolset JSON with fresh checksums, builds and contract-tests
  both variants, and opens a PR linking the passing run.
- `drift.yml`: diffs GitHub's hosted-runner toolset and Ubuntu codename
  list against ours in both directions (versions they added that we don't
  track, and versions we track that they dropped), and maintains one
  rolling `upstream-drift` issue.

## Beta label

Scaleway's `24.04-beta` tag lets the new build ship without touching the
existing production `24.04` image; the mirror flip to promote it is a
cutover step, out of scope for this repo (see below).

## Out of scope

- catthehacker `full` images and flavour images
- Windows and macOS images
- arm/v7
- Python, Ruby, PyPy, CodeQL toolcache entries
- GitHub Releases as a versioning mechanism
- Cutover work (mirror flip, old build removal, docs, `ubuntu-latest` flip)
