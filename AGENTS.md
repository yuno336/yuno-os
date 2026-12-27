# Yuno OS - Remote Agent Rules

- Target hardware: MSI Modern 14 B11SB-244VN with Intel Core i5-1135G7 (Tiger Lake-UP3), Intel Iris Xe + NVIDIA MX450 Optimus, 8 GB RAM.
- Base OS inside build container: Debian 13 (Trixie) amd64.
- Historical dumps from the previous laptop (refresh on the MSI before pruning): hardware-profile/my_lsmod.txt, hardware-profile/lspci.txt, hardware-profile/dri_list.txt.
- Guardrails:
  1. Do not patch KDE Plasma, KDE Frameworks, or Qt6 C++ source code. Rework UI strictly via QML, Plasmoids, KWin scripts, and look-and-feel configs.
  2. Do not merge XanMod patches into CachyOS kernel. Use linux-cachyos source/patches only.
  3. Do not guess-prune kernel drivers; use hardware-profile/my_lsmod.txt plus live-safe safelist.
  4. Always pass --no-install-recommends to apt-get.
  5. Never commit .deb or .iso binaries into git; upload artifacts to GitHub Releases with gh release upload.
- Build execution:
  - Run 01-yuno-kernel, 02-yuno-desktop, and 03-yuno-iso inside a privileged Debian Trixie Docker container with --device /dev/loop0 and /dev/loop-control mounted.
