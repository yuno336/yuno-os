# 02-yuno-desktop

Debian package sources for Yuno OS desktop tuning and UI customization.
Per `AGENTS.md`, **no KDE Plasma, KDE Frameworks, or Qt6 C++ source code is patched** — UI changes live strictly in QML, Plasmoids, KWin scripts, and config files.

## Packages

1. `yuno-tuning` (`yuno-tuning.deb`)
   - `/etc/systemd/zram-generator.conf` — zstd compressed swap sized for 8 GB RAM.
   - `/etc/sysctl.d/99-yuno-memory.conf` — VM tuning tailored for zram + low-latency desktop.
   - `/etc/default/earlyoom` — early OOM guard protecting compositor/session processes.
   - `/etc/udev/rules.d/61-yuno-gpu.rules` — stable `/dev/dri/yuno-igpu` and `/dev/dri/yuno-dgpu` symlinks.
   - `/etc/environment.d/90-yuno-gpu.conf` — MSI Modern 14 B11SB-244VN with Intel Iris Xe primary + NVIDIA MX450 PRIME offload defaults.
   - `/etc/skel/.config/baloofilerc` — disables Baloo background indexing to save RAM/I/O.
   - `/etc/apt/preferences.d/99-yuno-blacklist.pref` — apt blacklist preventing bloatware pulls.
2. `yuno-plasma-ui` (`yuno-plasma-ui.deb`)
   - Minimal Plasma 6 QML Plasmoid (`org.yuno.shell`) with `Loader { active: false }` lazy loading.

## Building

```bash
./build-debs.sh
```

Built `.deb` artifacts are written to `dist/` (gitignored) and must never be committed to git.
