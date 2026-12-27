# 01-yuno-kernel

Build tooling and kernel config fragments for Yuno OS's `linux-cachyos` kernel targeting MSI Modern 14 B11SB-244VN with Intel Core i5-1135G7 (Tiger Lake-UP3) on Debian 13 (Trixie) amd64.

## Rules

- Source/patches strictly from `linux-cachyos` (**no XanMod patches**).
- Capture `lsmod` on the MSI with AX201 Wi-Fi active. Replace `../hardware-profile/my_lsmod.txt` or pass the capture via `--lsmod`. If the dump lacks `iwlmvm`, as the historical dump does, the script skips `localmodconfig` and retains the seed drivers.
- Merge `fragments/yuno-tigerlake.config`, `fragments/yuno-live-safe.config` and the gaming fragment in that order. Keep the live kernel usable in VirtualBox and QEMU.
- Kernel builds with Clang/LLD (`LLVM=1 LLVM_IAS=1`); `dkms/99-yuno-clang.conf` ensures out-of-tree DKMS modules (such as `nvidia-kernel-dkms`) match the kernel toolchain.
- Output `.deb` files go to `dist/` (gitignored). Upload via `gh release upload`.

## Scripts

1. `./fetch-source.sh [--version <ver>] [--out <dir>] [--dry-run]`
2. `./configure-kernel.sh [--src <dir>] [--lsmod <file>] [--dry-run]`
3. `./build-deb.sh [--src <dir>] [--out <dir>] [--jobs <n>] [--dry-run]`
