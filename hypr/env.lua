-- Environment variables (migrated from ../variables/env_var.conf + env_var_nvidia.conf)
-- See https://wiki.hypr.land/configuring/core/environment-variables/
-- NOTE: uwsm users should prefer ~/.config/uwsm/env instead. Kept here to match old behavior.

-- Theming
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")

-- XDG
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Qt
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Carried over as-is from old config (unusual name, kept for fidelity):
hl.env("kvantum-dark", "qt6ct")

-- NVIDIA specific
hl.env("WLR_NO_HARDWARE_CURSORS", "1")
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
-- NVIDIA (card0) first = primary renderer: direct scanout for HDMI-A-2,
-- avoiding the cross-GPU present path that felt capped below 90 Hz.
-- NOTE: Aquamarine (0.16) aborts at startup if this contains by-path symlinks,
-- so use the real cardN nodes. With nvidia loaded via udev (not initramfs),
-- this machine reliably enumerates NVIDIA=card0, Intel=card1. Verify with:
--   readlink -f /dev/dri/by-path/pci-0000:01:00.0-card   # NVIDIA
--   readlink -f /dev/dri/by-path/pci-0000:00:02.0-card   # Intel
-- If both nodes exist in the opposite order, Hyprland still starts (just on
-- Intel primary) — swap the two paths below.
hl.env("AQ_DRM_DEVICES", "/dev/dri/card0:/dev/dri/card1")

-- Mozilla/Zen: allow the media process to reach /dev/nvidia* so VA-API
-- (NVDEC) hardware video decoding can be used. Without this, video decode
-- falls back to software.
hl.env("MOZ_DISABLE_RDD_SANDBOX", "1")
-- Don't let CUDA force a power boost just to decode video.
hl.env("CUDA_DISABLE_PERF_BOOST", "1")
