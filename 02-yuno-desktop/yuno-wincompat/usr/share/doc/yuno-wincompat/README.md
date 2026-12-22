# Yuno Windows Compatibility Layer (`yuno-wincompat`)

Unified Windows `.exe` runtime layer for Yuno OS (Debian 13 Trixie amd64, Intel UHD 630 + NVIDIA GTX 1650 Optimus, 8 GB RAM).

## Runners & `yuno-runner-mgr`

Runners are stored in `~/.local/share/yuno-wincompat/runners/` (system-wide optional path: `/opt/yuno-wincompat/runners/`).

- **`dw-proton` (Dawn-Winery Proton):** Priority backend for HoYoverse / Unity titles (`NT-API`, `NTSYNC`, Media Foundation compatibility). API endpoints configurable in `/etc/yuno-wincompat/runners.conf` (default: `dawn.wine` primary, `dawn-winery/dwproton-mirror` fallback).
- **`ge-proton` (GloriousEggroll GE-Proton):** Stable default for general Windows apps and games.
- **`wine` (System Wine 64/32):** Offline fallback and lightweight Win32 apps.

Commands:

```bash
yuno-runner-mgr status
yuno-runner-mgr install-dw-proton
yuno-runner-mgr install-ge-proton
yuno-runner-mgr update-all
yuno-runner-mgr set-default <dw-proton|ge-proton|wine>
```

## Running Windows Programs (`yuno-wine-run`)

Double-click any `.exe` (via `binfmt_misc` registration) or right-click in Dolphin → **Yuno Windows**, or run from terminal:

```bash
yuno-wine-run /path/to/app.exe
yuno-wine-run --runner dw-proton --nvidia /path/to/HoYoPlay/launcher.exe
yuno-wine-run --runner dw-proton --nvidia --cn /path/to/PetitPlanet.exe
yuno-wine-run --runner ge-proton --nvidia /path/to/game.exe
yuno-wine-run --isolated /path/to/app.exe
yuno-wine-run --winecfg /path/to/app.exe
yuno-wine-run --winetricks /path/to/app.exe
```

### Unified Prefix & Auto-Isolation
- By default, all apps share `~/.wine` with two-way symlinks for `Desktop`, `Documents`, `Downloads`, `Pictures`, and `Music`.
- `winemenubuilder` stays enabled so installed Windows programs appear in KDE Kickoff.
- Logs are saved per app to `/tmp/yuno-wine-<app-id>.log` (where `<app-id>` is a SHA-256 prefix of the resolved executable path).
- If an app crashes early (`< 12s`, non-zero exit) or hits known DLL/CLR/Unity conflicts on the shared prefix, it is automatically cloned into `~/.local/share/yuno-wine/isolated/<app-id>/` and retried there.
- Manual per-app runner choices are saved in `~/.local/share/yuno-wine/isolated/<app-id>.runner`.

### Resetting the Shared Prefix

```bash
rm -rf ~/.wine ~/.local/share/yuno-wincompat/bootstrapped.done
/usr/libexec/yuno-wincompat-bootstrap
```

## Anti-Cheat Limitation (HoYoKProtect)

Yuno OS uses **standard Wine/Proton compatibility layers only** — it does **not** include binary patchers or anti-cheat bypass tools. Titles protected by kernel-level anti-cheat (including **HoYoKProtect**) may fail to launch, disconnect, or restrict accounts depending on upstream anti-cheat vendor policy for Linux/Proton.
