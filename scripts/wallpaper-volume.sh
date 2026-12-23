#!/usr/bin/env bash
# Wallpaper (mpvpaper) volume/mute indicator and control for Waybar.
# Usage: wallpaper-volume.sh [status|up|down|set N|get|toggle]
#
# Keeps its own volume in ~/.cache/hyprland_wallpaper_volume (default 50%)
# and the mute state in ~/.cache/hyprland_wallpaper_sound (on/off). Changes
# are applied live to mpvpaper via mpv's IPC socket, without restarting it.

set -u

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
SOUND_STATE_FILE="$CACHE_DIR/hyprland_wallpaper_sound"
VOLUME_STATE_FILE="$CACHE_DIR/hyprland_wallpaper_volume"
DEFAULT_VOLUME="${WALLPAPER_VOLUME:-50}"
STEP="${WALLPAPER_VOLUME_STEP:-5}"

if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" ]]; then
  IPC_SOCKET="$XDG_RUNTIME_DIR/mpvpaper.sock"
else
  IPC_SOCKET="/tmp/mpvpaper-$(id -u).sock"
fi

ICON="󰸉" # Nerd Font md-wallpaper

mkdir -p "$CACHE_DIR"

write_atomic() { # file value
  printf '%s\n' "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"
}

sound_enabled() {
  [[ -r "$SOUND_STATE_FILE" && "$(cat "$SOUND_STATE_FILE" 2>/dev/null)" == "on" ]]
}

read_volume() {
  local v
  v=$(cat "$VOLUME_STATE_FILE" 2>/dev/null || true)
  if [[ "$v" =~ ^[0-9]+$ ]]; then
    (( v > 100 )) && v=100
    printf '%s\n' "$v"
  else
    printf '%s\n' "$DEFAULT_VOLUME"
  fi
}

send_mpv_property() { # property value (true/false/number)
  local prop="$1" value="$2"
  [[ -S "$IPC_SOCKET" ]] || return 0
  command -v python3 >/dev/null || return 0
  timeout 0.5 python3 - "$IPC_SOCKET" "$prop" "$value" >/dev/null 2>&1 <<'PY' || true
import json, socket, sys
prop, raw = sys.argv[2], sys.argv[3]
if raw == "true":
    value = True
elif raw == "false":
    value = False
else:
    try:
        value = int(raw)
    except ValueError:
        value = raw
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(0.3)
try:
    s.connect(sys.argv[1])
    s.sendall((json.dumps({"command": ["set_property", prop, value]}) + "\n").encode())
except OSError:
    pass
finally:
    s.close()
PY
}

refresh_waybar() {
  pkill -RTMIN+5 waybar 2>/dev/null || true
}

set_volume() {
  local vol="$1"
  [[ "$vol" =~ ^-?[0-9]+$ ]] || return 1
  (( vol < 0 )) && vol=0
  (( vol > 100 )) && vol=100
  write_atomic "$VOLUME_STATE_FILE" "$vol"
  send_mpv_property volume "$vol"
  refresh_waybar
}

toggle_mute() {
  local msg
  if sound_enabled; then
    write_atomic "$SOUND_STATE_FILE" "off"
    send_mpv_property mute true
    msg="Muted"
  else
    write_atomic "$SOUND_STATE_FILE" "on"
    send_mpv_property volume "$(read_volume)"
    send_mpv_property mute false
    msg="Enabled (volume $(read_volume)%)"
  fi
  refresh_waybar
  printf '%s\n' "$msg"
}

render_json() {
  local vol="$1"
  if sound_enabled; then
    printf '{"text":"%s\\n%02d%%","tooltip":"Wallpaper Sound: %02d%%\\nScroll to adjust • Click to mute","class":"enabled"}' \
      "$ICON" "$vol" "$vol"
  else
    printf '{"text":"%s\\nMute","tooltip":"Wallpaper Sound: muted (volume %02d%%)\\nScroll to adjust • Click to unmute","class":"muted"}' \
      "$ICON" "$vol"
  fi
}

case "${1:-status}" in
  status)
    vol=$(read_volume)
    printf '%s\n' "$(render_json "$vol")"
    ;;
  get)
    read_volume
    ;;
  set)
    set_volume "${2:-}" || exit 1
    ;;
  up)
    set_volume "$(( $(read_volume) + STEP ))"
    ;;
  down)
    set_volume "$(( $(read_volume) - STEP ))"
    ;;
  toggle)
    toggle_mute
    ;;
  *)
    echo "Usage: wallpaper-volume.sh [status|up|down|set N|get|toggle]" >&2
    exit 1
    ;;
esac
