# A733 GPU and NPU packages

Build ARM64 packages for Debian 13 and Ubuntu 26.04 on the Radxa Cubie A7Z.
Use the [Allwinner 6.6 kernel](https://github.com/chainsx/linux-sun55iw3-vendor/tree/linux-6.6) with matching headers.

| Package | Interface | Driver |
| --- | --- | --- |
| `a733-gpu-userspace` | Wayland EGL, GLES, GBM and OpenCL | `img-bxm-dkms` 1.4.9-1 |
| `a733-gpu-vulkan` | Vulkan with X11 WSI | Same PowerVR driver |
| `a733-npu-userspace` | OpenVX and NN extensions | `a733-galcore-dkms` 6.4.15.3.690884 |

Follow the [build and installation guide](GUIDE.md). Run `tests/hardware.sh` with Weston installed to check GPU rendering.
The A7Z passed GBM and Wayland tests on Debian and in an Ubuntu chroot.
Both used the Debian BSP kernel. NPU inference remains untested.

[Wayland setup](GPU-WAYLAND-SUPPORT.md) · [Test results](TESTING.md) · [Redistribution terms](NOTICE)
