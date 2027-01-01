# Test record

## Debian 13 and Ubuntu 26.04

The signed ARM64 repository was installed in disposable Debian 13 and Ubuntu
26.04 containers. Package dependency resolution, `dpkg --audit`, Wayland EGL
client setup, Weston headless softpipe, OpenVX ABI loading, NBG samples, and the
DKMS package lifecycle passed. NPU hardware was not tested.

## Cubie A7Z hardware

The board was retested over Wi-Fi/SSH on the fixed `6.6.98-vendor-sun60iw2`
kernel after installing `a733-gpu-userspace`. `pvrsrvkm` loaded BVNC
`36.56.104.183`, both RGX firmware images loaded, and `/dev/dri/renderD128`
was present. The package's hardware check passed with

```
check-gpu-runtime --hardware
GBM EGL vendor=Imagination Technologies renderer=PowerVR B-Series BXM-4-64
GBM GLES readback passed
```

This validates the package's PowerVR GBM/EGL/GLES path used by a Wayland DRM
compositor. The board image has no connected display and no resident compositor,
so a hardware Wayland client window was not claimed. `check-gpu-runtime
--container` separately validates the Wayland client path with Mesa softpipe.

Wi-Fi stayed connected through `wlan0` using the AIC8800D80 firmware. The SD
card remained at 200 MHz, four-bit UHS SDR104, 1.80 V. No SD timing or tuning
setting was changed.
