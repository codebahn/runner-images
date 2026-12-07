ARG UBUNTU_VERSION=24.04
ARG CODENAME=noble
FROM buildpack-deps:${CODENAME}

ARG UBUNTU_VERSION
ARG IMAGE_OS

LABEL org.opencontainers.image.source="https://github.com/codebahn/runner-images" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.description="Codebahn CI runner image, Ubuntu ${UBUNTU_VERSION}"

COPY toolsets/ /opt/toolsets/
COPY installers/ /opt/installers/

# Plain ENV, not entrypoint exports: act and forgejo-runner reach the image
# through docker exec, which only sees ENV. USER/RUNNER_USER and
# DEBIAN_FRONTEND match catthehacker: workflows run apt-get without setting it.
ENV DEBIAN_FRONTEND=noninteractive \
    AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache \
    RUNNER_TOOL_CACHE=/opt/hostedtoolcache \
    ImageOS=${IMAGE_OS} \
    IMAGE_OS=${IMAGE_OS} \
    RUN_TOOL_CACHE=/opt/hostedtoolcache \
    TOOLCACHE=/opt/hostedtoolcache \
    LSB_RELEASE=${UBUNTU_VERSION} \
    LSB_OS_VERSION=${UBUNTU_VERSION/./} \
    DEPLOYMENT_BASEPATH=/opt/runner \
    USER=root \
    RUNNER_USER=root

RUN bash /opt/installers/install-base.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-docker.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-git.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-go.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-node.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-yq.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-ssh-keys.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json

# Last, so a new version or commit rebuilds no layer above (D014).
ARG IMAGE_VERSION=dev
ARG REVISION=unknown
ENV ImageVersion=${IMAGE_VERSION}
LABEL org.opencontainers.image.version="${IMAGE_VERSION}" \
      org.opencontainers.image.revision="${REVISION}"
