ARG UBUNTU_VERSION=24.04
ARG CODENAME=noble
FROM buildpack-deps:${CODENAME}

ARG UBUNTU_VERSION
ARG IMAGE_OS

COPY toolsets/ /opt/toolsets/
COPY installers/ /opt/installers/

ENV AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache \
    RUNNER_TOOL_CACHE=/opt/hostedtoolcache \
    ImageOS=${IMAGE_OS}

RUN bash /opt/installers/install-base.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-docker.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-git.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-go.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-node.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-yq.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
RUN bash /opt/installers/install-ssh-keys.sh /opt/toolsets/ubuntu-${UBUNTU_VERSION}.json
