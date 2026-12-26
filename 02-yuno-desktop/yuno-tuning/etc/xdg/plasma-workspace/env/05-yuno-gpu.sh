#!/usr/bin/env sh
# Apply Optimus KWIN_DRM_DEVICES and Intel iHD VA-API only on target bare-metal hardware.
# Prevents KWin Wayland from failing on VMs (VMware/QEMU/VirtualBox) without yuno-igpu.
if [ -e /dev/dri/yuno-igpu ]; then
  if [ -e /dev/dri/yuno-dgpu ]; then
    export KWIN_DRM_DEVICES="/dev/dri/yuno-igpu:/dev/dri/yuno-dgpu"
  else
    export KWIN_DRM_DEVICES="/dev/dri/yuno-igpu"
  fi
  export LIBVA_DRIVER_NAME="iHD"
  export VDPAU_DRIVER="va_gl"
fi
