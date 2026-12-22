# Yuno OS - Overnight Build Checkpoint (`v0.1.0-alpha` → `v0.1.1-wincompat`)

Generated: 2026-12-22 (UTC)
Target hardware: Intel Core i5-10300H (Comet Lake-H) + Intel UHD 630 (`i915`, `card1`) / NVIDIA GTX 1650 Mobile (`nvidia`, `card0`) Optimus + 8 GB RAM.
Build container: `yuno-builder` (`Debian GNU/Linux 13.8 (trixie)` amd64, `--privileged`, `/dev/loop0`, `/dev/loop-control`).
Kernel reused: `linux-cachyos-lts 6.18.69-yuno` (Clang 19.1.7, ThinLTO, BTF, `KDEB_COMPRESS=zstd`) — **not recompiled** during Stages 1–5.

## 1. Git Branches & Releases

- Branch `fix/build-pipeline` (commit `cdf06f802849e12ebeb5c3ffece1f1b759ca5977`):
  - PR URL: https://github.com/yuno336/yuno-os/pull/new/fix/build-pipeline
  - Pre-release **`v0.1.0-alpha`**: https://github.com/yuno336/yuno-os/releases/tag/v0.1.0-alpha
- Branch `feat/wincompat-full` (branched from `fix/build-pipeline`):
  - PR URL: https://github.com/yuno336/yuno-os/pull/new/feat/wincompat-full
  - Pre-release **`v0.1.1-wincompat`**: https://github.com/yuno336/yuno-os/releases/tag/v0.1.1-wincompat

> **Release Asset Upload Note (`HTTP 401` on `uploads.github.com`):**
> `api.github.com` and `github.com` work normally in the remote sandbox (both tags/pre-releases were created via `gh release create`), but `uploads.github.com` returned `HTTP 401: Bad credentials` from the sandbox proxy when running `gh release upload`. No workarounds/bypasses were attempted.
> All built binary artifacts remain intact on the VM (gitignored) and ready to upload from a local machine or authorized CI runner:
>
> ```bash
> # v0.1.0-alpha (from artifacts/)
> gh release upload v0.1.0-alpha --clobber \
>   artifacts/linux-image-6.18.69-yuno_202612221456-1_amd64.deb \
>   artifacts/linux-headers-6.18.69-yuno_202612221456-1_amd64.deb \
>   artifacts/linux-libc-dev_202612221456-1_amd64.deb \
>   artifacts/linux-image-6.18.69-yuno-dbg_202612221456-1_amd64.deb \
>   artifacts/yuno-tuning.deb \
>   artifacts/yuno-plasma-ui.deb \
>   artifacts/yuno-os-20261222-amd64.iso \
>   artifacts/yuno-os-20261222-amd64.iso.sha256 \
>   artifacts/SHA256SUMS.txt
>
> # v0.1.1-wincompat (from artifacts-v0.1.1/)
> gh release upload v0.1.1-wincompat --clobber \
>   artifacts-v0.1.1/yuno-tuning_0.1.1_all.deb \
>   artifacts-v0.1.1/yuno-wincompat_0.1.0_amd64.deb \
>   artifacts-v0.1.1/yuno-os-0.1.1-wincompat-amd64.iso \
>   artifacts-v0.1.1/SHA256SUMS.txt
> ```

## 2. ISO Size Comparison & Checksums

| Release | ISO Filename | Size (bytes) | Size (MiB) | SHA-256 |
| --- | --- | ---: | ---: | --- |
| `v0.1.0-alpha` | `artifacts/yuno-os-20261222-amd64.iso` | `1029701632` | 982 MiB | `3b74546fc1f410e52f46e78997d6ebadc16aa2776c2f94fc3faed76cd09e1ec4` |
| `v0.1.1-wincompat` | `artifacts-v0.1.1/yuno-os-0.1.1-wincompat-amd64.iso` | `1651212288` | 1575 MiB | `f1b121cb0d73a2ba4771539dfd9d3d40cc517d5ff9b97ef3703c16c1e035d8c1` |

Delta: **+593 MiB** (+621,510,656 bytes), covering `wine64`, `wine32:i386`, `libvulkan1:i386`, `gamemode`, `winetricks`, `icoutils`, `fonts-noto-cjk`, `fonts-noto-core`, `fonts-liberation`, GStreamer plugins, `yuno-tuning 0.1.1`, and `yuno-wincompat 0.1.0`.

Other `v0.1.1-wincompat` artifacts (`artifacts-v0.1.1/SHA256SUMS.txt`):
- `yuno-tuning_0.1.1_all.deb` (4.0K): `b213c5e69ae89e0cf7e91ac4d3ecf5bcf090857c68c4e509ef89882b2b13fa40`
- `yuno-wincompat_0.1.0_amd64.deb` (11K): `cac9839fa21f192f9fe249fb6204daff8412f724a5b66ea5bababda44b891bf5`

Backup directory `artifacts-base-kernel/` preserves `linux-*-6.18.69-yuno*.deb`, `linux-libc-dev_202612221456-1_amd64.deb`, and `yuno-plasma-ui.deb`.

## 3. Kernel Config Verification (`linux-image-6.18.69-yuno`)

Inspected `/boot/config-6.18.69-yuno` directly from `artifacts-base-kernel/linux-image-6.18.69-yuno_202612221456-1_amd64.deb`:

| Symbol | Current (`6.18.69-yuno`) | Action Taken |
| --- | --- | --- |
| `CONFIG_NTSYNC` | `=m` | Added `/etc/modules-load.d/yuno-ntsync.conf` in `yuno-tuning 0.1.1` to autoload `ntsync`, AND changed fragment `01-yuno-kernel/fragments/yuno-cometlake.config` to `CONFIG_NTSYNC=y` for future rebuilds. |
| `CONFIG_BINFMT_MISC` | `=y` | Built-in; ready for `update-binfmts`. |
| `CONFIG_FUTEX` | `=y` | Built-in. |
| `CONFIG_OVERLAY_FS` | `=m` | Module available (live-safe). |
| `CONFIG_SPLIT_LOCK_DETECT` | *(symbol absent in 6.18)* | Kernel has `CONFIG_X86_BUS_LOCK_DETECT=y`; sysctl uses `-kernel.split_lock_detect = 0` so `systemd-sysctl` ignores safely if key is absent. |

## 4. Upstream Proton Runner API Verification (Live from HOST)

1. **DW-Proton (`Dawn-Winery/dwproton`):**
   - `https://api.github.com/repos/Dawn-Winery/dwproton/releases/latest` → **HTTP 404** (moved off `Dawn-Winery/dwproton` on GitHub).
   - Verified official primary host: **`https://dawn.wine/api/v1/repos/dawn-winery/dwproton/releases/latest`** → **HTTP 200**, latest tag `dwproton-11.0-20` (`2026-12-21T14:02:53Z`), assets:
     - `dwproton-11.0-20-x86_64.tar.xz` (353,132,780 bytes)
     - `dwproton-11.0-20-x86_64.sha512sum` (161 bytes)
   - Verified official GitHub mirror fallback: **`https://api.github.com/repos/dawn-winery/dwproton-mirror/releases/latest`** → **HTTP 200**, latest tag `dwproton-11.0-20` (`2026-12-21T14:19:28Z`), identical asset schema.
2. **GE-Proton (`GloriousEggroll/proton-ge-custom`):**
   - **`https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest`** → **HTTP 200**, latest tag `GE-Proton11-19` (`2026-12-14T19:26:15Z`), assets:
     - `GE-Proton11-19-x86_64.tar.gz` (599,002,993 bytes) — note `-x86_64` suffix vs `-aarch64`!
     - `GE-Proton11-19-x86_64.sha512sum` (159 bytes)
3. `yuno-runner-mgr` reads `/etc/yuno-wincompat/runners.conf`, tries `dawn.wine` first then `dwproton-mirror`, filters `x86_64\.(tar\.xz|tar\.zst|tar\.gz)$`, and verifies `.sha512sum`.

## 5. Debian 13 (Trixie) Package Status in `v0.1.1-wincompat` ISO

### Installed cleanly (`03-yuno-iso/build-v0.1.1.log`):
- Local Yuno packages: `yuno-tuning (0.1.1)`, `yuno-wincompat (0.1.0)`, `yuno-plasma-ui (0.1.0)`, `linux-image-6.18.69-yuno (202612221456-1)` (+ `linux-headers-6.18.69-yuno`, `linux-libc-dev`).
- Multiarch & Wine/Vulkan: `wine64 (10.0~repack-6)`, `wine32:i386 (10.0~repack-6)`, `libvulkan1:amd64 (1.4.309.0-1)`, `libvulkan1:i386 (1.4.309.0-1)`, `vulkan-tools`, `binfmt-support (2.2.2-7)`.
- Gaming/UX helpers: `gamemode (1.8.2-2)`, `gamemode-daemon (1.8.2-2)`, `icoutils (0.32.3-6)`, `cabextract (1.11-2)`, `curl (8.14.1-2+deb13u7)`, `jq (1.7.1-6+deb13u4)`, `zstd (1.5.7+dfsg-1+deb13u1)`, `xz-utils (5.8.1-1+deb13u2)`, `unzip (6.0-29+deb13u1)`, `winetricks (20250102-1)`, `libnotify-bin (0.8.6-1)`, `kdialog (4:25.04.0-1)`.
- Fonts: `fonts-liberation (1:2.1.5-3)`, `fonts-noto-core (20201225-2)`, `fonts-noto-cjk (1:20240730+repack1-1)`.
- GStreamer: `gstreamer1.0-libav (1.26.2-1+deb13u1)`, `gstreamer1.0-plugins-good (1.26.2-1+deb13u3)`, `gstreamer1.0-plugins-bad (1.26.2-3+deb13u4)`, `gstreamer1.0-plugins-ugly (1.26.3-4+deb13u1)`.

### Skipped / Fallback:
- `umu-launcher`: **not available** in Debian 13 (Trixie) repositories; `yuno-wincompat-runner` falls back cleanly to direct Proton invocation (`STEAM_COMPAT_DATA_PATH`, `STEAM_COMPAT_CLIENT_INSTALL_PATH`, `PROTONPATH`).

### Note on Locales inside `v0.1.1-wincompat` ISO:
- In the built `yuno-os-0.1.1-wincompat-amd64.iso`, `locale-gen` generated `en_US.UTF-8` and `zh_CN.UTF-8` cleanly.
- `vi_VN.UTF-8` was skipped during that ISO build because Debian `/etc/locale.gen` uses `vi_VN UTF-8` (without `.UTF-8` in column 1). **Fixed in `03-yuno-iso/config/hooks/live/0900-yuno-finalize.hook.chroot`** on `feat/wincompat-full` for the next ISO build.

## 6. `earlyoom` Drop-in Verification (Zero `dpkg` Conflict)

- Inspected `earlyoom (1.8.2-1)` unit file:
  - `EnvironmentFile=-/etc/default/earlyoom`
  - `ExecStart=/usr/bin/earlyoom $EARLYOOM_ARGS`
- `yuno-tuning (0.1.1)` does **not** contain `/etc/default/earlyoom`. Instead it installs:
  - `/usr/share/yuno-tuning/earlyoom` (with `--avoid` protecting core compositor/session processes plus `wineserver|wine64|wine|umu-run|HoYoPlay|YuanShen|StarRail|ZenlessZoneZero|PetitPlanet|Game\.exe`).
  - `/etc/systemd/system/earlyoom.service.d/10-yuno.conf` (`EnvironmentFile=-/usr/share/yuno-tuning/earlyoom`).
- Verified in `03-yuno-iso/build-v0.1.1.log`: both `earlyoom (1.8.2-1)` and `yuno-tuning (0.1.1)` installed and configured cleanly with zero file-overwrite conflict.

## 7. Compliance & Lint

- `shellcheck -x` passed with **0 errors / 0 warnings** across all 14 shell scripts & sourced configs.
- Zero KDE/Qt C++ modifications; zero XanMod patches; `--no-install-recommends` enforced everywhere; zero binary patchers or anti-cheat bypass tools included.
- Working tree contains **no** `.deb` or `.iso` files.
