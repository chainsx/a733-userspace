#!/bin/bash
# Run only in a disposable ARM64 container with vendor headers and modules.
set -euo pipefail
cd "$(dirname "$0")/.."
k=6.6.98-vendor-sun60iw2
test -f "/usr/src/linux-headers-$k/include/generated/utsrelease.h"
test -e /run/.containerenv || test -e /.dockerenv
packages=(a733-gpu-userspace a733-gpu-vulkan a733-npu-userspace a733-galcore-dkms)
export DEBIAN_FRONTEND=noninteractive
install -Dm644 out/site/KEY.gpg /etc/apt/keyrings/a733.gpg
sed "s|^URIs: .*|URIs: file://$PWD/out/site/debian/|" out/site/a733.sources >/etc/apt/sources.list.d/a733.sources
apt-get update -o Dir::Etc::sourcelist=sources.list.d/a733.sources -o Dir::Etc::sourceparts=- -o APT::Update::Error-Mode=any
apt-get install -y --no-install-recommends "${packages[@]}"
test "$(modinfo -k "$k" -F version galcore)" = 6.4.15.3.690884
test "$(modinfo -k "$k" -F vermagic galcore | cut -d' ' -f1)" = "$k"
strings "$(modinfo -k "$k" -n galcore)" | grep -Fx 'allwinner,npu'
test -s /usr/lib/aarch64-linux-gnu/a733-npu/include/VX/vx_khr_nn.h
tests/runtime.sh
apt-get purge -y "${packages[@]}"
original=$(modinfo -k "$k" -n galcore)
[[ $original == */kernel/bsp/* ]]
test ! -e /usr/lib/aarch64-linux-gnu/a733-gpu
test ! -e /usr/lib/aarch64-linux-gnu/a733-npu
hash=$(sha256sum "$original")
if test -e "/kernel-lib/modules/$k/kernel/bsp/drivers/npu/aw_nna_galcore/galcore.ko"; then
    cmp "$original" "/kernel-lib/modules/$k/kernel/bsp/drivers/npu/aw_nna_galcore/galcore.ko"
fi
echo "Restored vendor galcore $hash"
apt-get install -y --no-install-recommends "${packages[@]}"
test "$(modinfo -k "$k" -F version galcore)" = 6.4.15.3.690884
test -z "$(dpkg --audit)"
tests/runtime.sh
