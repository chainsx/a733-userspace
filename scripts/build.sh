#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(dpkg --print-architecture) == arm64 ]] || { echo "Use an ARM64 builder." >&2; exit 1; }
export LC_ALL=C
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1798675200}
revision=${REVISION:-8}
[[ $revision =~ ^[1-9][0-9]*$ ]]
mkdir -p out .build
scripts/fetch.sh > .build/manifest
scripts/mesa.sh
stage=$(mktemp -d "$PWD/.build/packages.XXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/debs"
gpuver=24.2.6603887
npuver=6.4.15.3.690884
gpu=/usr/lib/aarch64-linux-gnu/a733-gpu
npu=/usr/lib/aarch64-linux-gnu/a733-npu
package() {
    local pkg=$1 version=$2 arch=$3 deps=$4 desc=$5
    local root=$stage/$pkg
    mkdir -p "$root/DEBIAN" "$root/usr/share/doc/$pkg"
    cat > "$root/DEBIAN/control" <<CONTROL
Package: $pkg
Version: $version-$revision
Architecture: $arch
Maintainer: chainsx <i@chainsx.cn>
Section: non-free/libs
Priority: optional
Depends: $deps
Homepage: https://github.com/chainsx/a733-userspace
Description: $desc
CONTROL
    case "$pkg" in
        a733-gpu-userspace)
            cat >> "$root/DEBIAN/control" <<'META'
Provides: a733-wayland-egl
Conflicts: xserver-xorg-img-bxm
Replaces: xserver-xorg-img-bxm
Recommends: img-bxm-dkms
META
            ;;
        a733-npu-userspace)
            echo 'Provides: a733-openvx-runtime' >> "$root/DEBIAN/control"
            ;;
        a733-galcore-dkms)
            echo 'Recommends: linux-headers-vendor-sun60iw2' >> "$root/DEBIAN/control"
            ;;
    esac
    cp .build/manifest "$root/usr/share/doc/$pkg/sources.txt"
    cp NOTICE "$root/usr/share/doc/$pkg/copyright"
    if [[ $pkg == a733-gpu-userspace ]]; then
        cp GPU-WAYLAND-SUPPORT.md "$root/usr/share/doc/$pkg/"
    fi
    chmod -R go-w "$root"
    dpkg-deb --root-owner-group -Zxz -z4 --build "$root" "$stage/debs/"
}

# Extract data only. Ignore the vendor display manager, Xorg and maintainer scripts.
dpkg-deb -x .cache/xserver-xorg-img-bxm_1.21.1-2_arm64.deb "$stage/img"
img=$stage/img/usr/lib
g=$stage/a733-gpu-userspace
mkdir -p "$g$gpu/dri" "$g$gpu/OpenCL" "$g/usr/lib/firmware" "$g/usr/bin" "$g/usr/share/doc/a733-gpu-userspace"
cp .build/mesa-24.0.1/docs/license.rst "$g/usr/share/doc/a733-gpu-userspace/Mesa-license.rst"
cp "$stage/img/lib/firmware"/rgx.{fw,sh}.36.56.104.183 "$g/usr/lib/firmware/"
for name in GLESv1_CM_PVR_MESA GLESv2_PVR_MESA PVRScopeServices PVROCL glslcompiler pvr_dri_support srv_um sutu_display usc; do
    cp -a "$img/lib$name.so"* "$g$gpu/"
done
printf '%s\n' "$gpu/libPVROCL.so.1" > "$g$gpu/OpenCL/pvr.icd"
dri=$stage/img/usr/local/lib/dri
cp "$dri/pvr_dri.so" "$g$gpu/dri/"
for name in sunxi-drm; do
    cmp "$dri/pvr_dri.so" "$dri/${name}_dri.so"
    ln -s pvr_dri.so "$g$gpu/dri/${name}_dri.so"
done
for dir in egl gbm mapi/es1api mapi/es2api mapi/shared-glapi; do
    find ".build/mesa-out/src/$dir" -maxdepth 1 ! -type d -name 'lib*.so*' -exec cp -a -t "$g$gpu/" {} +
done
readelf -d "$g$gpu/libEGL.so.1" | grep -F 'libwayland-client.so.0'
# Remove temporary Meson build paths from the locally compiled libraries.
for lib in libEGL.so.1.0.0 libgbm.so.1.0.0 libGLESv1_CM.so.1.1.0 libGLESv2.so.2.0.0 libglapi.so.0.0.0; do
    chrpath -d "$g$gpu/$lib"
done
# Headless compositors use Mesa software rendering without a DRM node.
install -m644 .build/mesa-out/src/gallium/targets/dri/libgallium_dri.so "$g$gpu/dri/swrast_dri.so"
chrpath -d "$g$gpu/dri/swrast_dri.so"
strip --strip-unneeded "$g$gpu/dri/swrast_dri.so"
cc -O2 -Wall -Werror -I.build/mesa-24.0.1/include tests/wayland.c -o "$g$gpu/wayland-check" \
    -L"$g$gpu" -Wl,-rpath-link,"$g$gpu" -lEGL -lGLESv2 -lwayland-client -lwayland-egl
install -m755 scripts/a733-gpu-env "$g/usr/bin/"
install -m755 scripts/check-gpu-runtime "$g/usr/bin/"
    # Keep the vendor front end in a separate directory.  The PVR DRI binary
    # is tied to Radxa's EGL/GBM ABI and can crash when paired with a generic
    # Mesa front end.  The generic front end remains the Wayland client path.
    vendor="$g$gpu/vendor"
    mkdir -p "$vendor/dri"
    cp -a "$stage/img/usr/local/lib/libEGL.so"* "$stage/img/usr/local/lib/libgbm.so"* \
        "$stage/img/usr/local/lib/libGLESv1_CM.so"* "$stage/img/usr/local/lib/libGLESv2.so"* \
        "$stage/img/usr/local/lib/libglapi.so"* "$vendor/"
    cp -a "$stage/img/usr/local/lib/dri/pvr_dri.so" "$vendor/dri/"
    for name in GLESv1_CM_PVR_MESA GLESv2_PVR_MESA PVRScopeServices PVROCL \
                glslcompiler pvr_dri_support srv_um sutu_display usc; do
        cp -a "$img/lib$name.so"* "$vendor/"
    done
    install -m755 scripts/a733-gpu-hw-env "$g/usr/bin/"
    cc -O2 -Wall -Werror tests/gbm.c -o "$g$gpu/gbm-check" \
        -L"$g$gpu" -Wl,-rpath-link,"$g$gpu" -lgbm -lEGL -lGLESv2
    package a733-gpu-userspace "$gpuver" arm64 \
    'libc6 (>= 2.36), libgcc-s1, libstdc++6, libdrm2, libexpat1, libudev1, libwayland-client0, libwayland-server0, libwayland-egl1, libxcb-dri2-0, libxcb-dri3-0, libxcb-present0, libxcb-randr0, libxcb-sync1, libxcb-xfixes0, libx11-xcb1, libxshmfence1, zlib1g, ocl-icd-libopencl1' \
    'Allwinner A733 PowerVR firmware, EGL for Wayland, GLES, GBM and OpenCL'

v=$stage/a733-gpu-vulkan
mkdir -p "$v$gpu"
cp -a "$img"/lib{VK_IMG,ufwriter}.so* "$stage/img/usr/local/lib/libpvr_mesa_wsi.so" "$v$gpu/"
cat > "$v$gpu/img.json" <<JSON
{"file_format_version":"1.0.0","ICD":{"library_path":"$gpu/libVK_IMG.so.1","api_version":"1.3.0"}}
JSON
package a733-gpu-vulkan "$gpuver" arm64 \
    "a733-gpu-userspace (= $gpuver-$revision), libvulkan1, libx11-6, libx11-xcb1, libxcb1, libxcb-dri3-0, libxcb-present0, libxcb-xfixes0, libxcb-sync1, libxcb-randr0, libxcb-shm0, libxshmfence1, libudev1" \
    'Allwinner A733 PowerVR Vulkan ICD for X11'

src=$stage/a733-galcore-dkms/usr/src/a733-galcore-$npuver
mkdir -p "$src"
tar -xzf .cache/galcore.tar.gz --strip-components=3 -C "$src" --wildcards '*/drivers/galcore/*'
patch --batch --fuzz=0 -d "$src" -p1 < galcore-linux-6.6.patch
sed "s/@VERSION@/$npuver/g" dkms.conf.in > "$src/dkms.conf"
control=$stage/a733-galcore-dkms/DEBIAN
mkdir -p "$control"
for hook in postinst prerm; do
    sed "s/@VERSION@/$npuver/g" "scripts/dkms-$hook" > "$control/$hook"
    chmod 755 "$control/$hook"
done
package a733-galcore-dkms "$npuver" arm64 'dkms (>= 3), make, gcc, libelf-dev' \
    'Vivante galcore module for the A733 vendor kernel 6.6'

n=$stage/a733-npu-userspace
mkdir -p "$n$npu/lib" "$n/usr/bin" "$n/usr/lib/udev/rules.d"
while read -r _ file; do
    if [[ $file == lib*.so* ]]; then
        install -m644 ".cache/$file" "$n$npu/lib/"
    fi
done < sources.sha256
ln -s libOpenVX.so.1.3.0 "$n$npu/lib/libOpenVX.so.1"
ln -s libOpenVX.so.1 "$n$npu/lib/libOpenVX.so"
# shellcheck disable=SC2016
strings "$n$npu/lib/libGAL.so" | grep -Fx '$VERSION$6.4.15:690884$'
strings "$n$npu/lib/libGAL.so" | grep -Fx '/dev/galcore'
mkdir -p "$n$npu/include" "$n/usr/lib/modules-load.d"
tar -xzf .cache/galcore.tar.gz --strip-components=4 -C "$n$npu/include" --wildcards '*/vendor/unified/inc/VX/*'
cc -O2 -Wall -Werror -I"$n$npu/include" tests/openvx.c -o "$n$npu/openvx-check" \
    -L"$n$npu/lib" -Wl,-rpath-link,"$n$npu/lib" -lOpenVX
cc -O2 -Wall -Werror -I"$n$npu/include" src/nbg.c -o "$n$npu/nbg" \
    -L"$n$npu/lib" -Wl,-rpath-link,"$n$npu/lib" -lOpenVX
install -m755 scripts/a733-nbg-run scripts/a733-vpm-run "$n/usr/bin/"
echo galcore > "$n/usr/lib/modules-load.d/a733-galcore.conf"
install -m755 scripts/check-npu-runtime scripts/a733-npu-env "$n/usr/bin/"
echo 'KERNEL=="galcore", GROUP="render", MODE="0660"' > "$n/usr/lib/udev/rules.d/70-a733-galcore.rules"
package a733-npu-userspace "$npuver" arm64 \
    "a733-galcore-dkms (= $npuver-$revision), python3, libc6 (>= 2.36), libstdc++6, libgcc-s1" \
    'Vivante Unified OpenVX runtime for the A733 galcore NPU'

cp .build/manifest "$stage/debs/BUILD-MANIFEST.txt"
(cd "$stage/debs" && sha256sum ./*.deb >> BUILD-MANIFEST.txt)
rm -rf out/debs
mv "$stage/debs" out/debs
