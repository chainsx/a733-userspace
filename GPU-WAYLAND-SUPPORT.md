# GPU runtime and Wayland

`a733-gpu-userspace` contains two isolated runtime paths for the A733 PowerVR
stack.

- `a733-gpu-env` selects the Mesa 24.0.1 Wayland EGL/GLES/GBM front end. It is
  used for Wayland client applications and for software-rendered CI checks.
- `a733-gpu-hw-env` selects Radxa's matching 24.2@6603887 EGL/GBM/GLES front
  end and the `pvr_dri.so` driver. It is used by a Wayland compositor that
  renders through DRM/GBM.

The vendor DRI binary is ABI-sensitive. Keeping its EGL/GBM front end separate
prevents an incompatible generic Mesa front end from crashing during EGL
initialisation. The wrapper is process-local and does not replace system Mesa.

Check the target board with

```sh
check-gpu-runtime --hardware
# equivalent to
a733-gpu-hw-env /usr/lib/aarch64-linux-gnu/a733-gpu/gbm-check
```

The check opens `/dev/dri/renderD128`, creates a GBM EGL ES2 pbuffer, reports the
PowerVR renderer, and performs a readback. `check-gpu-runtime --container`
checks the Wayland client path with Weston and Mesa softpipe. A Wayland client
requires a running compositor. Vulkan remains an X11 WSI package and is not
claimed as native Wayland Vulkan support.
