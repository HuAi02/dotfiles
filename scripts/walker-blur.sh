#!/usr/bin/env bash
# Full-screen blurred backdrop behind Walker, matching the wallpaper selector.
# Watches Hyprland layer events so it works for every Walker invocation
# (app launcher, dmenu, media menu, ...).

set -u

DIR="${XDG_CACHE_HOME:-$HOME/.cache}/walker-blur"
CONF="$DIR/config.jsonc"
CSS="$DIR/style.css"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
LOCK="$RUNTIME/walker-blur.lock"
SOCK="$RUNTIME/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket2.sock"
BLUR_PID=""

mkdir -p "$DIR"
cat > "$CSS" <<'EOF'
* { font-size: 0; min-height: 0; padding: 0; margin: 0; }
window#waybar { background: rgba(0, 0, 0, 0.01); border: none; border-radius: 0; }
EOF

stop_blur() {
  if [[ -n "$BLUR_PID" ]]; then
    kill "$BLUR_PID" 2>/dev/null || true
    wait "$BLUR_PID" 2>/dev/null || true
    BLUR_PID=""
  fi
}

start_blur() {
  stop_blur
  command -v waybar >/dev/null 2>&1 || return 0
  command -v jq >/dev/null 2>&1 || return 0

  local mon width
  mon=$(hyprctl layers -j 2>/dev/null |
    jq -r 'to_entries[] | select(.value.levels | to_entries | map(.value[]?.namespace) | index("walker")) | .key' |
    head -n1)
  [[ -n "$mon" ]] || mon=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1)
  [[ -n "$mon" ]] || return 0

  width=$(hyprctl monitors -j 2>/dev/null | jq -r --arg m "$mon" '.[] | select(.name == $m) | .width' | head -n1)
  [[ "$width" =~ ^[0-9]+$ ]] || return 0

  jq -n --arg mon "$mon" --argjson width "$width" '{
      name: "walker-blur",
      layer: "top",
      position: "left",
      width: $width,
      exclusive: false,
      passthrough: true,
      "gtk-layer-shell": true,
      output: [$mon],
      "modules-center": []
    }' > "$CONF"

  waybar -c "$CONF" -s "$CSS" </dev/null >/dev/null 2>&1 &
  BLUR_PID=$!
}

trap 'stop_blur' EXIT INT TERM

exec 9>"$LOCK"
flock -n 9 || exit 0

misses=0
while :; do
  if [[ ! -S "$SOCK" ]]; then
    misses=$((misses + 1))
    (( misses > 5 )) && exit 0
    sleep 1
    continue
  fi
  misses=0

  while IFS= read -r line; do
    case "$line" in
      openlayer\>\>walker) start_blur ;;
      closelayer\>\>walker) stop_blur ;;
    esac
  done < <(nc -U "$SOCK" 2>/dev/null)
  sleep 1
done
