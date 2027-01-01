# PowerVR on Wayland

Use the A733 vendor kernel, img-bxm-dkms and the matching RGX firmware.
Run graphics applications as a member of the render and video groups.

- Start the compositor with `a733-gpu-hw-env weston`. This selects Radxa EGL and GBM.
- Run clients with `a733-gpu-env your-program`. This selects Mesa 24.0.1 Wayland EGL.
- Use `check-gpu-runtime --hardware` to test GBM and GLES without a compositor.
- Use `check-gpu-runtime --wayland-hardware` inside a running Wayland session.
- Run `tests/hardware.sh` to test both paths with an isolated headless Weston GL compositor.

Both hardware checks reject software renderers. The Wayland check reads and swaps four frames.
The separate `--container` check forces software rendering.

The EGL patch queries the PowerVR DRI interface for supported APIs.
It skips Gallium-only features on the proprietary driver.
The wrappers leave system Mesa unchanged. The optional Vulkan ICD supports X11 WSI only.
