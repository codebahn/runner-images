ARG UBUNTU_VERSION=24.04
ARG CODENAME=noble
FROM buildpack-deps:${CODENAME}

ARG UBUNTU_VERSION
ARG IMAGE_OS

COPY toolsets/ /opt/toolsets/

ENV AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache \
    RUNNER_TOOL_CACHE=/opt/hostedtoolcache \
    ImageOS=${IMAGE_OS}
