# Codebahn CI job container: Ubuntu base with a GitHub-style toolcache so
# actions/setup-go and actions/setup-node resolve baked versions offline.
#
# Maintenance:
#   - yq: bump YQ_VERSION and YQ_SHA256 (linux_amd64 asset from
#       https://github.com/mikefarah/yq/releases).
#   - Go/Node: update the version:sha256 pairs in GO_VERSIONS / NODE_VERSIONS.
#       go:   curl -fsSL 'https://go.dev/dl/?mode=json&include=all' \
#               | jq -r '.[]|select(.stable).files[]|select(.os=="linux" and .arch=="amd64" and .kind=="archive")|"\(.version) \(.sha256)"'
#       node: curl -fsSL https://nodejs.org/dist/latest-vNN.x/SHASUMS256.txt | grep -E 'linux-x64\.tar\.xz$'

ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}
ARG UBUNTU_VERSION

ENV DEBIAN_FRONTEND=noninteractive

# Shim layer: base OS tooling every job-level action expects.
# libatomic1: Node.js official linux-x64 binaries link libatomic.so.1.
RUN apt-get update && \
    apt-get install --no-install-recommends -y \
        ca-certificates \
        curl \
        git \
        git-lfs \
        jq \
        wget \
        zip \
        unzip \
        xz-utils \
        zstd \
        gnupg \
        sudo \
        openssh-client \
        python3 \
        python3-pip \
        docker.io \
        libatomic1 && \
    rm -rf /var/lib/apt/lists/*

RUN mkdir -p /opt/hostedtoolcache /github

ENV AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache
ENV RUNNER_TOOL_CACHE=/opt/hostedtoolcache

# ImageOS derives from UBUNTU_VERSION's major component (e.g. 24.04 -> ubuntu24).
# ENV values can't do shell substring expansion, and the S6 contract test runs
# `docker run image bash -c "..."`, which passes its command as arguments to
# ENTRYPOINT rather than replacing it. So we compute ImageOS once at build
# time into an entrypoint script that exports it before exec'ing the command.
RUN major="${UBUNTU_VERSION%%.*}" && \
    printf 'AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache\nRUNNER_TOOL_CACHE=/opt/hostedtoolcache\nImageOS=ubuntu%s\n' "$major" >> /etc/environment && \
    printf '#!/bin/sh\nexport ImageOS=ubuntu%s\nexec "$@"\n' "$major" > /usr/local/bin/ci-entrypoint.sh && \
    chmod +x /usr/local/bin/ci-entrypoint.sh
ENTRYPOINT ["/usr/local/bin/ci-entrypoint.sh"]
CMD ["bash"]

# Known github.com SSH host keys, so actions using git+ssh don't prompt.
RUN mkdir -p /etc/ssh && \
    { \
    echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl'; \
    echo 'github.com ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg='; \
    echo 'github.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCj7ndNxQowgcQnjshcLrqPEiiphnt+VTTvDP6mHBL9j1aNUkY4Ue1gvwnGLVlOhGeYrnZaMgRK6+PKCUXaDbC7qtbW8gIkhL7aGCsOr/C56SJMy/BCZfxd1nWzAOxSDPgVsmerOBYfNqltV9/hWCqBywINIR+5dIg6JTJ72pcEpEjcYgXkE2YEFXV1JHnsKgbLWNlhScqb2UmyRkQyytRLtL+38TGxkxCflmO+5Z8CSSNY7GidjMIZ7Q4zMjA2n1nGrlTDkzwDCsw+wqFPGQA179cnfGWOWRVruj16z6XyvxvjJwbz0wQZ75XK5tKSb7FNyeIEs4TT4jk+S4dhPeAUC5y+bDYirYgM4GC7uEnztnZyaVWQ7B381AK4Qdrwt51ZqExKbQpTUNn+EjqoTwvqNj4kqx5QUCI0ThS/YkOxJCXmPUWZbhjpCg56i+2aB6CmK2JGhn57K5mj0MNdBXA4/WnwH6XoPWJzK5Nyu2zB3nAZp+S5hpQs+p1vN1/wsjk='; \
    } >> /etc/ssh/ssh_known_hosts

# yq: pinned release binary, SHA256-verified.
ARG YQ_VERSION=4.53.6
ARG YQ_SHA256=c5f056448f973ae7d39b5401949648a78f2dc1947d6a8eb65be60d5c504b9385
RUN curl -fsSL "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_amd64" -o /usr/local/bin/yq && \
    echo "${YQ_SHA256}  /usr/local/bin/yq" | sha256sum -c - && \
    chmod +x /usr/local/bin/yq

# setup-* discover tools here via AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache.
ENV TOOLCACHE=/opt/hostedtoolcache

# Pinned "version:sha256" pairs. Go matches forgejo go.mod (go 1.25 /
# toolchain 1.26); Node covers the active majors (>= 20 per forgejo engines).
ARG GO_VERSIONS="\
1.25.10:42d4f7a32316aa66591eca7e89867256057a4264451aca10570a715b3637ba70 \
1.26.3:2b2cfc7148493da5e73981bffbf3353af381d5f93e789c82c79aff64962eb556"
ARG NODE_VERSIONS="\
22.22.3:2e5d13569282d016861fae7c8f935e741693c269101a5bebcf761a5376d1f99f \
24.16.0:d804845d34eddc21dc1092b519d643ef40b1f58ec5dec5c22b1f4bd8fabde6c9 \
26.3.0:0ce210831380ab75a5fec0d3fb6b5af0958898016b2cae51cc2fa11057d2f77e"

# Go: download each pinned version from go.dev, verify SHA256, install into the toolcache.
RUN set -eu; \
    for e in ${GO_VERSIONS}; do \
        v="${e%%:*}"; s="${e#*:}"; \
        dir="${TOOLCACHE}/go/${v}/x64"; mkdir -p "$dir"; \
        curl -fsSL "https://go.dev/dl/go${v}.linux-amd64.tar.gz" -o /tmp/go.tgz; \
        echo "${s}  /tmp/go.tgz" | sha256sum -c -; \
        tar -xzf /tmp/go.tgz --strip-components=1 -C "$dir"; rm /tmp/go.tgz; \
        touch "${dir}.complete"; echo "baked go ${v}"; \
    done

# Node: download each pinned version from nodejs.org, verify SHA256, install into the toolcache.
RUN set -eu; \
    for e in ${NODE_VERSIONS}; do \
        v="${e%%:*}"; s="${e#*:}"; \
        dir="${TOOLCACHE}/node/${v}/x64"; mkdir -p "$dir"; \
        curl -fsSL "https://nodejs.org/dist/v${v}/node-v${v}-linux-x64.tar.xz" -o /tmp/node.txz; \
        echo "${s}  /tmp/node.txz" | sha256sum -c -; \
        tar -xJf /tmp/node.txz --strip-components=1 -C "$dir"; rm /tmp/node.txz; \
        touch "${dir}.complete"; echo "baked node ${v}"; \
    done

# Newest baked Node onto PATH so `node` resolves without setup-node.
RUN ln -sf "${TOOLCACHE}/node/26.3.0/x64/bin/node" /usr/local/bin/node && \
    ln -sf "${TOOLCACHE}/node/26.3.0/x64/bin/npm" /usr/local/bin/npm && \
    ln -sf "${TOOLCACHE}/node/26.3.0/x64/bin/npx" /usr/local/bin/npx
