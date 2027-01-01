#!/bin/sh
# Install build dependencies in a disposable ARM64 Debian 13 environment.
set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends apt-utils bison build-essential ca-certificates \
    chrpath cmake curl flex gnupg gpgv libdrm-dev libegl1-mesa-dev libgbm-dev libgles2-mesa-dev libelf-dev libexpat1-dev libudev-dev \
    libwayland-dev libwayland-egl-backend-dev libxkbcommon-dev libzstd-dev meson \
    ninja-build patch pkg-config python3-mako python3-packaging python3-yaml \
    wayland-protocols xz-utils zlib1g-dev
