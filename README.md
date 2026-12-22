# Yuno OS

Custom Debian 13 (Trixie) amd64 desktop OS monorepo tuned for:

- **CPU:** Intel Core i5-10300H (Comet Lake-H)
- **GPU:** Intel UHD 630 (`i915`, `00:02.0`, `card1` / `renderD128`) + NVIDIA GeForce GTX 1650 Mobile (`nvidia`, `01:00.0`, `card0` / `renderD129`) Optimus
- **Memory:** 8 GB RAM
- **Storage / Net / Platform:** Intel SSD 670p NVMe (`nvme`), MediaTek MT7921 Wi-Fi 6 (`mt7921e`), Realtek RTL8111/8168 GbE (`r8169`), ASUS WMI (`asus_nb_wmi` / `asus_armoury`)

Hardware reference dumps live in [`hardware-profile/`](hardware-profile/).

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
