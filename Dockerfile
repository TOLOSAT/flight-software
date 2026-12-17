# Copyright (c) TOLOSAT 2026
# SPDX-License-Identifier: Apache-2.0

# Flight Software Dockerfile

FROM alpine:3.22.8@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f AS devtools

LABEL version="1.3"
LABEL description="TOLOSAT Flight Software build environment"

ARG CPPCHECK_VERSION=2.7
ARG CPPCHECK_SHA256=5fd20549bb2fabf9a8026f772779d8cc6a5782c8f17500408529f7747afbc526

ENV DOCKER_WARNING=no
ENV PATH="/usr/lib/llvm19/bin:${PATH}"

RUN apk add --no-cache \
    'bash=5.2.37-r0' \
    'build-base=0.5-r3' \
    'ca-certificates=20261020-r0' \
    'cmake=3.31.7-r1' \
    'clang19-extra-tools=19.1.7-r6' \
    'curl=8.14.1-r4' \
    'gcompat=1.1.0-r4' \
    'git=2.49.1-r0' \
    'libstdc++=14.2.0-r6' \
    'make=4.4.1-r3' \
    'python3=3.12.16-r0' \
    'qemu-system-arm=10.0.0-r1' \
    'tar=1.35-r3' \
    'xz=5.8.5-r0'

RUN curl -fsSL \
      "https://github.com/cppcheck-opensource/cppcheck/archive/refs/tags/${CPPCHECK_VERSION}.tar.gz" \
      -o /tmp/cppcheck.tar.gz && \
    printf '%s  %s\n' "${CPPCHECK_SHA256}" /tmp/cppcheck.tar.gz | sha256sum -c - && \
    tar -xzf /tmp/cppcheck.tar.gz -C /tmp && \
    cmake -S "/tmp/cppcheck-${CPPCHECK_VERSION}" -B /tmp/cppcheck-build \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr/local \
      -DBUILD_TESTS=OFF && \
    cmake --build /tmp/cppcheck-build -j2 && \
    cmake --install /tmp/cppcheck-build && \
    rm -rf /tmp/cppcheck.tar.gz "/tmp/cppcheck-${CPPCHECK_VERSION}" /tmp/cppcheck-build && \
    cppcheck --version | grep -Fx "Cppcheck ${CPPCHECK_VERSION}"

WORKDIR /workspace

CMD ["/bin/sh"]

FROM devtools AS flight-software

ARG TARGETARCH
ARG ARM_GCC_VERSION=16.2.rel1

ENV ARM_GCC_HOME=/opt/arm-gnu-toolchain
ENV PATH="/opt/arm-gnu-toolchain/bin:${PATH}"

# Select toolchain archive based on host architecture
RUN case "${TARGETARCH}" in \
      amd64) \
        ARM_HOST="x86_64"; \
        ARM_SHA256="1d5335acd8f4174f7bade99840a136b6996e5c6156147d41356939dc4d13c2d2" ;; \
      arm64) \
        ARM_HOST="aarch64"; \
        ARM_SHA256="c31a799867bd47b532e24d3d330ca12f61799343e1140a0ab522f03847cc30e2" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}"; exit 1 ;; \
    esac && \
    ARM_ARCHIVE="arm-gnu-toolchain-${ARM_GCC_VERSION}-${ARM_HOST}-arm-none-eabi.tar.xz" && \
    ARM_URL="https://gitlab.arm.com/api/v4/projects/tooling%2Fgnu-toolchains-for-arm/packages/generic/gnu-toolchain/${ARM_GCC_VERSION}/${ARM_ARCHIVE}" && \
    mkdir -p /opt && \
    curl -fsSL "${ARM_URL}" -o /tmp/arm-gcc.tar.xz && \
    printf '%s  %s\n' "${ARM_SHA256}" /tmp/arm-gcc.tar.xz | sha256sum -c - && \
    tar -xJf /tmp/arm-gcc.tar.xz -C /opt && \
    mv "/opt/arm-gnu-toolchain-${ARM_GCC_VERSION}-${ARM_HOST}-arm-none-eabi" \
       "${ARM_GCC_HOME}" && \
    rm /tmp/arm-gcc.tar.xz

# Verify toolchain
RUN arm-none-eabi-gcc --version && \
    arm-none-eabi-gcc -dumpmachine | grep -x 'arm-none-eabi'

