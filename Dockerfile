# Unified Dockerfile for m8c-rg35xx-knulli
# Supports both native ARM64 and x86_64 cross-compilation builds
#
# Usage:
#   Native ARM64:  docker build --build-arg BUILD_MODE=native --platform linux/arm64 -t m8c-knulli .
#   Cross-compile: docker build --build-arg BUILD_MODE=cross -t m8c-knulli .
#
# Configurable args:
#   M8C_REPO:            GitHub repository for m8c (default: laamaa/m8c)
#   M8C_VERSION:         m8c git ref: tag, branch, or commit (default: v1.7.10)
#   LINUX_KERNEL_VERSION: Linux kernel version (default: 4.9.170)

ARG BUILD_MODE=cross
ARG TARGETPLATFORM=linux/amd64
ARG M8C_REPO=laamaa/m8c
ARG M8C_VERSION=v1.7.10
ARG LINUX_KERNEL_VERSION=4.9.170

# =============================================================================
# Base stage: common setup for all builds
# =============================================================================
FROM ubuntu:22.04 AS base

ARG LINUX_KERNEL_VERSION
ENV DEBIAN_FRONTEND=noninteractive
ENV LINUX_KERNEL_VERSION=${LINUX_KERNEL_VERSION}

WORKDIR /build

# =============================================================================
# Cross-compilation stage (x86_64 host -> ARM64 target)
# =============================================================================
FROM base AS cross

# Install packages with GPG key handling for cross-compilation
RUN apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    apt-get update && \
    apt-get install -y gnupg && \
    apt-key adv --keyserver keyserver.ubuntu.com --recv-keys 3B4FE6ACC0B21F32 871920D1991BC93C && \
    apt-get update && \
    apt-get install -y \
    wget \
    tar \
    make \
    gcc \
    sed \
    crossbuild-essential-arm64 \
    ca-certificates \
    bc \
    libssl-dev \
    pkg-config \
    dos2unix \
    file \
    && rm -rf /var/lib/apt/lists/*

# Download and extract Knulli ARM64 toolchain
RUN wget -O aarch64-buildroot-linux-gnu_sdk-buildroot.tar.gz \
    https://github.com/knulli-cfw/toolchains/releases/download/rg35xx-plush-sdk-20240421/aarch64-buildroot-linux-gnu_sdk-buildroot.tar.gz \
    && tar -xzf aarch64-buildroot-linux-gnu_sdk-buildroot.tar.gz \
    && rm aarch64-buildroot-linux-gnu_sdk-buildroot.tar.gz

ENV BUILD_MODE=cross

# =============================================================================
# Native ARM64 stage
# =============================================================================
FROM --platform=linux/arm64 base AS native

# Install packages including SDL2 dev libraries for native compilation
RUN apt-get update && apt-get install -y \
    wget \
    tar \
    make \
    gcc \
    sed \
    ca-certificates \
    bc \
    libssl-dev \
    pkg-config \
    dos2unix \
    libsdl2-dev \
    build-essential \
    git \
    python3 \
    libserialport-dev \
    autoconf \
    automake \
    libtool \
    file \
    && rm -rf /var/lib/apt/lists/*

# Set up environment variables for native compilation
ENV CC=gcc
ENV CXX=g++
ENV PKG_CONFIG_PATH=/usr/lib/aarch64-linux-gnu/pkgconfig
ENV SDL_CONFIG=/usr/bin/sdl2-config
ENV BUILD_MODE=native

# =============================================================================
# Final stage: select based on BUILD_MODE arg
# =============================================================================
FROM ${BUILD_MODE} AS final

# Download and extract Linux kernel (uses LINUX_KERNEL_VERSION from ENV, set in base)
RUN wget https://cdn.kernel.org/pub/linux/kernel/v4.x/linux-${LINUX_KERNEL_VERSION}.tar.gz && \
    tar -xzf linux-${LINUX_KERNEL_VERSION}.tar.gz && \
    rm linux-${LINUX_KERNEL_VERSION}.tar.gz

# Download Knulli Linux config file
RUN wget -O linux-sunxi64-legacy.config \
    https://raw.githubusercontent.com/knulli-cfw/distribution/knulli-main/board/batocera/allwinner/h700/linux-sunxi64-legacy.config

# Declare M8C args after kernel download to preserve cache when only M8C_* changes
ARG M8C_REPO
ARG M8C_VERSION

# Download m8c source (works with tags, branches, or commit hashes)
RUN wget -O m8c.tar.gz https://github.com/${M8C_REPO}/archive/${M8C_VERSION}.tar.gz \
    && tar -xzf m8c.tar.gz \
    && mv m8c-* m8c \
    && rm m8c.tar.gz

# Ensure the output directory exists
RUN mkdir -p /build/compiled/m8c

# Copy build script and launcher
COPY build_script.sh /build/build_script.sh
COPY m8c.sh /build/m8c.sh
RUN chmod +x /build/build_script.sh /build/m8c.sh && \
    dos2unix /build/build_script.sh /build/m8c.sh

CMD ["/bin/bash", "/build/build_script.sh"]
