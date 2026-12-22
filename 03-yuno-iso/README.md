# 03-yuno-iso

Debian 13 (Trixie) amd64 `live-build` configuration for generating the Yuno OS Live ISO.

## Requirements

Run inside a **privileged Debian Trixie Docker container** with loop devices mounted:

```bash
docker run --rm --privileged \
  --device /dev/loop0 \
  --device /dev/loop-control \
  -v "$PWD":/repo -w /repo/03-yuno-iso \
  debian:trixie \
  ./build-iso.sh
```

## Rules

- Always enforce `--no-install-recommends` (`--apt-recommends false` and `--apt-options "--yes --no-install-recommends"` in `auto/config`).
- Copy locally built `.deb` artifacts (`01-yuno-kernel/dist/*.deb`, `02-yuno-desktop/dist/*.deb`) into `config/packages.chroot/` during build time only — they are gitignored and must never be committed.
- Built `.iso` images are written to `dist/` (gitignored). Upload via `gh release upload`.
