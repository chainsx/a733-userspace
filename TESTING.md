# Test record

## ARM64 packages

Revision 9 passed signed APT installation and `dpkg --audit` in fresh Debian 13
and Ubuntu 26.04.1 containers. Both loaded 34 GPU and 13 NPU libraries.
Weston with softpipe passed the Wayland test and failed the hardware check as expected.
The OpenVX loader and NBG sample checks passed. No NPU inference was run.

## Radxa Cubie A7Z

The board booted Debian 13 with `6.6.98-vendor-sun60iw2` build 11.
It used `img-bxm-dkms 1.4.9-1` and `a733-gpu-userspace 24.2.6603887-9`.

Run `tests/hardware.sh` as a user with access to the render node.
Both native Debian and an Ubuntu 26.04.1 chroot passed on the same A7Z kernel.

| Test | Result |
| --- | --- |
| GBM GLES readback | PowerVR B-Series BXM-4-64 |
| Weston 14 headless GL compositor | PowerVR B-Series BXM-4-64 |
| Wayland GLES client | PowerVR B-Series BXM-4-64, four frames read and swapped |

On Debian, `a733-gpu-env weston-simple-egl` rendered 192 frames in five seconds.
The process loaded the packaged PVR DRI and GLES libraries.
No physical display or Ubuntu kernel was tested.
