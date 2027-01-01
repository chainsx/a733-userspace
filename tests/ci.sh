#!/bin/bash
# Test a fresh userspace install without target kernel headers.
set -euo pipefail
cd "$(dirname "$0")/.."
test -e /run/.containerenv || test -e /.dockerenv
export DEBIAN_FRONTEND=noninteractive
install -Dm644 out/site/KEY.gpg /etc/apt/keyrings/a733.gpg
sed "s|^URIs: .*|URIs: file://$PWD/out/site/debian/|" out/site/a733.sources >/etc/apt/sources.list.d/a733.sources
apt-get update -o APT::Update::Error-Mode=any
apt-get install -y --no-install-recommends weston python3 a733-gpu-userspace a733-gpu-vulkan a733-npu-userspace
tests/runtime.sh
test -z "$(dpkg --audit)"
