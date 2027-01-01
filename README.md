# A733 userspace for ARM64

Build a signed APT repository for Debian 13 and Ubuntu 26.04.
The target is the Radxa Cubie A7 family running the Allwinner 6.6 vendor kernel.

| Package | Interface | Kernel requirement |
| --- | --- | --- |
| a733-gpu-userspace | Wayland EGL, GLES 1/2, GBM, OpenCL and RGX firmware | img-bxm-dkms 1.4.9-1 |
| a733-gpu-vulkan | Optional IMG Vulkan ICD with X11 WSI | Same PowerVR module |
| a733-npu-userspace | Vivante Unified OpenVX, NN extension, headers and ReLU test | Matching galcore DKMS package |
| a733-galcore-dkms | galcore 6.4.15.3.690884 for /dev/galcore | 6.6.x-vendor-sun60iw2 headers |

## Build

Use a disposable ARM64 Debian 13 environment. Install dependencies as root.
Run the other commands as the repository owner.

```sh
sudo scripts/build-deps.sh
scripts/build.sh
export GNUPGHOME="$PWD/.keys"
install -d -m700 "$GNUPGHOME"
gpg --quick-gen-key 'A733 local APT archive' rsa3072 sign 1y
scripts/repository.sh
```

Generate the signing key once. Keep the key directory private.
Set APT_SIGNING_KEY to a primary fingerprint when the keyring contains multiple keys.
Set REPO_URL to the final HTTPS base URL for hosting.
The default uses a local file URI. The APT user needs read access to that path.

The build checks every download against sources.sha256.
Find the packages and manifest in out/debs. The signed repository is in out/site.
Increase REVISION for each package update.

## Install

Install matching vendor headers and img-bxm-dkms before the graphics packages.
Use headers with the libbpf const fix on Ubuntu 26.04.
Compare the signing fingerprint against the archive owner's published fingerprint.

```sh
gpg --show-keys --fingerprint out/site/KEY.gpg
sudo install -Dm644 out/site/KEY.gpg /etc/apt/keyrings/a733.gpg
sudo install -Dm644 out/site/a733.sources /etc/apt/sources.list.d/a733.sources
sudo apt-get update
sudo apt-get install a733-gpu-userspace a733-gpu-vulkan a733-npu-userspace
dkms status
modinfo -F version galcore
```

For an offline install, copy out/debs to the target and use `sudo apt install ./out/debs/*.deb`.
APT still needs access to any missing dependencies.
Reboot after DKMS replacement. Use a session with render group access.

```sh
check-gpu-runtime --hardware
check-gpu-runtime --wayland-hardware  # In a running Wayland session
check-npu-runtime --hardware
a733-gpu-env your-wayland-program
a733-npu-env your-openvx-program
```

## Migration

The wrappers select private libraries per process. System Mesa remains available.
The GPU package conflicts with Radxa's Xorg bundle. Review APT's removal plan before installing.
This stack supplies the EGL, GLES, GBM and compute interfaces without replacing Xorg or the display manager.
See [GPU support](GPU-WAYLAND-SUPPORT.md) for presentation limits.

The vendor galcore 6.4.18.6.904649 and Unified 6.4.15.3.690884 use different ABIs.
The DKMS package installs the matching driver and archives the original.
Purge both NPU packages and reboot to restore the vendor driver.
The older npu-runtime exports VIPLite and vpm_run. Applications using libVIPhal need an OpenVX port.
Use headers under /usr/lib/aarch64-linux-gnu/a733-npu/include and link against its sibling lib directory.
Keep this BSP stack separate from Linux 7.3 powervr and etnaviv.

## Verification and publication

Run tests/hardware.sh on the A7Z with Weston installed.
Run tests/ci.sh in a disposable ARM64 container.
Run tests/packages.sh with the vendor kernel modules and headers installed.
The latter test purges and reinstalls packages. See [test results](TESTING.md).

The manual Actions workflow builds and tests both distributions.
Publication from main requires GitHub Pages, the APT_GPG_PRIVATE_KEY secret and the publish input.
Use a dedicated, noninteractive archive signing key. Review NOTICE before distributing vendor files.
