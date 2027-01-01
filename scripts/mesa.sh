#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
tar -xf .cache/mesa.tar.xz -C .build

# The vendor PVR DRI implementation exposes private config attributes that are
# outside Mesa's public translation table. Keep the Wayland EGL front end from
# indexing that table with a vendor-only value.
if ! grep -q 'Ignore private PVR attributes' .build/mesa-24.0.1/src/egl/drivers/dri2/egl_dri2.c; then
    patch --batch --fuzz=0 -d .build/mesa-24.0.1 -p1 < mesa-pvr.patch
fi

meson setup --reconfigure .build/mesa-out .build/mesa-24.0.1 \
    --prefix=/usr --libdir=lib/aarch64-linux-gnu/a733-gpu --buildtype=release \
    -Dplatforms=wayland -Dglx=disabled -Dgallium-drivers=swrast -Dvulkan-drivers= \
    -Dllvm=disabled -Dshared-glapi=enabled -Dgles1=enabled -Dgles2=enabled \
    -Dgbm=enabled -Degl=enabled -Dglvnd=false -Dzstd=disabled -Dbuild-tests=false
# Keep Radxa's PVR DRI driver. Build only the matching Wayland front ends.
ninja -C .build/mesa-out -j"${JOBS:-$(nproc)}" \
    src/gallium/targets/dri/libgallium_dri.so \
    src/egl/libEGL.so.1.0.0 src/gbm/libgbm.so.1.0.0 \
    src/mapi/shared-glapi/libglapi.so.0.0.0 src/mapi/es1api/libGLESv1_CM.so.1.1.0 \
    src/mapi/es2api/libGLESv2.so.2.0.0
