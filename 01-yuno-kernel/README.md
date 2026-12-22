# 01-yuno-kernel

Build tooling and kernel config fragments for Yuno OS's `linux-cachyos` kernel targeting Intel Core i5-10300H (Comet Lake-H) on Debian 13 (Trixie) amd64.

## Rules

- Source/patches strictly from `linux-cachyos` (**no XanMod patches**).
- Driver pruning uses `../hardware-profile/my_lsmod.txt` (`localmodconfig`) merged with `fragments/yuno-live-safe.config` — never guess-prune.
- Kernel builds with Clang/LLD (`LLVM=1 LLVM_IAS=1`); `dkms/99-yuno-clang.conf` ensures out-of-tree DKMS modules (such as `nvidia-kernel-dkms`) match the kernel toolchain.
- Output `.deb` files go to `dist/` (gitignored). Upload via `gh release upload`.

## Scripts

1. `./fetch-source.sh [--version <ver>] [--out <dir>] [--dry-run]`
2. `./configure-kernel.sh [--src <dir>] [--lsmod <file>] [--dry-run]`
3. `./build-deb.sh [--src <dir>] [--out <dir>] [--jobs <n>] [--dry-run]`
