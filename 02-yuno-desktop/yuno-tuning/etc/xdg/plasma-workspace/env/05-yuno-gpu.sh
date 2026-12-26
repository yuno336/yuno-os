#!/usr/bin/env sh
# Apply Optimus KWIN_DRM_DEVICES and Intel iHD VA-API only on target bare-metal hardware.
# Inside VMs without hardware 3D acceleration (e.g. QEMU -virgl or VMware without 3D),
# switch KWin Wayland to QPainter (KWIN_COMPOSE=Q) so kwin_wayland never crash-loops on DRI2/EGL.
if [ -e /dev/dri/yuno-igpu ]; then
  if [ -e /dev/dri/yuno-dgpu ]; then
    export KWIN_DRM_DEVICES="/dev/dri/yuno-igpu:/dev/dri/yuno-dgpu"
  else
    export KWIN_DRM_DEVICES="/dev/dri/yuno-igpu"
  fi
  export LIBVA_DRIVER_NAME="iHD"
  export VDPAU_DRIVER="va_gl"
elif command -v systemd-detect-virt >/dev/null 2>&1 && systemd-detect-virt --vm --quiet; then
  has_hw_gpu=0
  for v in /sys/class/drm/card*/device/vendor; do
    [ -r "${v}" ] || continue
    case "$(cat "${v}" 2>/dev/null)" in
      0x8086|0x1002|0x10de) has_hw_gpu=1 ;;
    esac
  done
  if [ "${has_hw_gpu}" -eq 0 ]; then
    if command -v eglinfo >/dev/null 2>&1; then
      egl_out="$(eglinfo -p gbm 2>&1 || eglinfo -p surfaceless 2>&1 || true)"
      if printf '%s' "${egl_out}" | grep -qiE 'llvmpipe|softpipe|failed to create|eglInitialize failed'; then
        export KWIN_COMPOSE=Q
        export LIBGL_ALWAYS_SOFTWARE=1
      fi
    elif [ ! -e /dev/dri/renderD128 ]; then
      export KWIN_COMPOSE=Q
      export LIBGL_ALWAYS_SOFTWARE=1
    fi
  fi
fi
