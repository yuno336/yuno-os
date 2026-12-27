# Yuno OS

Yuno OS targets the **MSI Modern 14 B11SB-244VN** exclusively and uses Debian 13 (Trixie) amd64.

- **CPU** Intel Core i5-1135G7 (Tiger Lake-UP3, 4 cores / 8 threads, AVX-512)
- **Display** Intel Iris Xe G7 80EU (`i915`, `0000:00:02.0`) drives the primary display.
- **PRIME render offload** NVIDIA GeForce MX450 (TU117M Turing, 2 GB GDDR5, `0000:01:00.0`) uses `nvidia-drm` and `nvidia-kernel-dkms`.
- **Memory and storage** 8 GB DDR4-3200 (one SO-DIMM), zstd zram up to 4 GiB, 512 GB PCIe Gen3 x4 NVMe
- **Wireless** Intel Wi-Fi 6 AX201 (`iwlwifi`) and Bluetooth 5.1/5.2 (`btintel`)
- **Audio and platform** Tiger Lake-LP SOF stereo speakers, NVIDIA HDMI, `msi-wmi` and `msi-ec`

The checked-in [hardware dumps](hardware-profile/) describe the previous laptop. Refresh them on the MSI before pruning drivers. The live-safe fragment remains enabled for VirtualBox and QEMU.

## Monorepo Layout

1. [`01-yuno-kernel/`](01-yuno-kernel/) — `linux-cachyos` kernel source fetcher, hardware-profile config generator (`my_lsmod.txt` + live-safe safelist), Clang/LLD `.deb` builder, and DKMS Clang configuration.
2. [`02-yuno-desktop/`](02-yuno-desktop/) — Debian package sources for `yuno-tuning` (zram, sysctl, earlyoom, Optimus GPU routing, Baloo disable, apt preferences blacklist) and `yuno-plasma-ui` (minimal QML-only Plasma 6 scaffold with lazy `Loader`).
3. [`03-yuno-iso/`](03-yuno-iso/) — Debian `live-build` configuration, package list, chroot finalization hook, and ISO build script.

## Rules & Constraints

See [`AGENTS.md`](AGENTS.md) for mandatory guardrails:
- Do not patch KDE Plasma, KDE Frameworks, or Qt6 C++ source code.
- Do not merge XanMod patches into the CachyOS kernel (`linux-cachyos` only).
- Do not guess-prune kernel drivers; base pruning on `hardware-profile/my_lsmod.txt` plus `fragments/yuno-live-safe.config`.
- Always pass `--no-install-recommends` to `apt-get`.
- Never commit `.deb` or `.iso` binaries to git; publish build artifacts via GitHub Releases (`gh release upload`).

## Build Order (Privileged Debian Trixie Container)

Run builds inside a privileged Debian 13 (Trixie) Docker container with `--device /dev/loop0` and `--device /dev/loop-control` mounted:

1. `01-yuno-kernel`: `./fetch-source.sh` → `./configure-kernel.sh` → `./build-deb.sh`
2. `02-yuno-desktop`: `./build-debs.sh`
3. `03-yuno-iso`: `./build-iso.sh`
