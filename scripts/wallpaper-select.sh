#!/bin/bash
# Hyprland Wallpaper Selector
# Usage: wallpaper-select.sh [--sort | --restore | --toggle-sound]
# Dependencies: rofi, imagemagick, ffmpeg, notify-send, hyprpaper, mpvpaper, jq

WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
FIXED_JPG="$WALLPAPER_DIR/wallpaper.jpg"
LAST_SELECTED_FILE="$HOME/.cache/hyprland_last_wallpaper_path.txt"
SOUND_STATE_FILE="$HOME/.cache/hyprland_wallpaper_sound"
VOLUME_STATE_FILE="$HOME/.cache/hyprland_wallpaper_volume"
HYPRPAPER_CONF="$HOME/.config/hypr/hyprpaper.conf"
CACHE_DIR="$HOME/.cache/rofi_wallpapers_v2"
ROFI_THEME="$HOME/.config/rofi/themes/wallpaper-select-theme.rasi"
BLUR_HELPER_DIR="$HOME/.cache/wallpaper-select-blur"
BLUR_HELPER_CONF="$BLUR_HELPER_DIR/config.jsonc"
BLUR_HELPER_CSS="$BLUR_HELPER_DIR/style.css"
BLUR_HELPER_PID=""
THEME_DIR="$HOME/.cache/wallpaper-theme"
THEME_SCRIPT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)/wallpaper-theme.py"
THEME_ENV="$THEME_DIR/rofi.env"
DEFAULT_VOLUME="${WALLPAPER_VOLUME:-50}"

if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" ]]; then
  IPC_SOCKET="$XDG_RUNTIME_DIR/mpvpaper.sock"
else
  IPC_SOCKET="/tmp/mpvpaper-$(id -u).sock"
fi

MPVPAPER_BIN="${MPVPAPER_BIN:-$(command -v mpvpaper || true)}"
if [[ -z "$MPVPAPER_BIN" && -x "$HOME/.local/bin/mpvpaper" ]]; then
  MPVPAPER_BIN="$HOME/.local/bin/mpvpaper"
fi

# ── helpers ─────────────────────────────────────────────────────────────
is_video() {
  case "${1,,}" in
    *.mp4|*.mkv|*.webm|*.mov|*.m4v|*.avi) return 0 ;;
    *) return 1 ;;
  esac
}

get_focused_monitor_res() {
  hyprctl monitors -j | jq -r '.[] | select(.focused==true) | "\(.width) \(.height)"'
}

# returns "w h" for a file (single identify invocation)
get_img_dims() {
  identify -format '%w %h' "$1"
}

suggest_fit_mode() {
  read -r img_w img_h < <(get_img_dims "$1")
  if (( img_h > img_w )); then
    echo "tile-candidate"
  else
    echo "cover"
  fi
}

generate_tiled_wallpaper() {
  local src="$1" out="$2"
  read -r mon_w mon_h < <(get_focused_monitor_res)
  local resized="/tmp/_tile_resized_$$.png"
  convert "$src" -resize x"${mon_h}" "$resized"
  convert "$resized" -write mpr:TILE +delete -size "${mon_w}x${mon_h}" tile:mpr:TILE "$out"
  rm -f "$resized"
}

# extract a single frame from a video (for hyprlock still)
video_frame() {
  local src="$1" dst="$2" size="$3" seek="${4:-1}"
  # cache paths may keep the video's .mp4 extension, so write via a .jpg temp
  local tmp="${dst}.tmp.jpg"
  if ffmpeg -loglevel error -ss "$seek" -i "$src" -frames:v 1 \
    -vf "scale=${size}:force_original_aspect_ratio=increase,crop=${size}" \
    -y "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$dst"
  else
    rm -f "$tmp"
    return 1
  fi
}

# square selector thumbnail: full image centered over a blurred fill
make_square_thumb() {
  local src="$1" dst="$2" px="$3"
  local tmp="${dst}.tmp.jpg" frame="${dst}.frame.jpg"
  local input="$src"

  if is_video "$src"; then
    if ! ffmpeg -loglevel error -ss 1 -i "$src" -frames:v 1 -q:v 2 -y "$frame" 2>/dev/null; then
      ffmpeg -loglevel error -ss 0 -i "$src" -frames:v 1 -q:v 2 -y "$frame" 2>/dev/null || {
        rm -f "$frame"
        return 1
      }
    fi
    input="$frame"
  fi

  if convert "$input" -auto-orient -write mpr:orig +delete \
    \( mpr:orig -resize "${px}x${px}^" -gravity center -extent "${px}x${px}" -blur 0x$((px / 20)) \) \
    \( mpr:orig -resize "${px}x${px}" \) \
    -gravity center -composite -quality 88 "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$dst"
  else
    rm -f "$tmp"
    rm -f "$frame"
    return 1
  fi
  rm -f "$frame"
}

# ── mpvpaper / wallpaper sound helpers ──────────────────────────────────
sound_enabled() {
  [[ -r "$SOUND_STATE_FILE" ]] && [[ "$(cat "$SOUND_STATE_FILE" 2>/dev/null)" == "on" ]]
}

wallpaper_volume() {
  local v
  v=$(cat "$VOLUME_STATE_FILE" 2>/dev/null || true)
  if [[ "$v" =~ ^[0-9]+$ ]]; then
    (( v > 100 )) && v=100
    echo "$v"
  else
    echo "$DEFAULT_VOLUME"
  fi
}

mpvpaper_options() {
  local opts="--loop --panscan=1.0 --hwdec=auto-safe --input-ipc-server=$IPC_SOCKET --volume=$(wallpaper_volume)"
  if sound_enabled; then
    echo "$opts --mute=no"
  else
    echo "$opts --mute=yes"
  fi
}

start_mpvpaper() {
  local path="$1"
  killall mpvpaper 2>/dev/null
  rm -f "$IPC_SOCKET"
  setsid -f "$MPVPAPER_BIN" -p \
    -o "$(mpvpaper_options)" \
    ALL "$path" </dev/null >/dev/null 2>&1
}

toggle_wallpaper_sound() {
  local script_dir msg
  script_dir="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
  msg=$(bash "$script_dir/wallpaper-volume.sh" toggle)
  notify-send "Wallpaper Sound" "$msg"
}

update_wallpaper_theme() {
  [[ -f "$THEME_SCRIPT" ]] || return 0
  command -v python3 >/dev/null 2>&1 || return 0
  python3 "$THEME_SCRIPT" "$FIXED_JPG" >/dev/null 2>&1 || true
}

# ── apply wallpaper (auto-switches hyprpaper / mpvpaper) ───────────────
apply_wallpaper() {
  local selected_path="$1"
  local silent="${2:-0}"
  local selected_name
  selected_name=$(basename "$selected_path")

  if is_video "$selected_path"; then
    if [[ -z "$MPVPAPER_BIN" ]]; then
      notify-send "Video Wallpaper Failed" "mpvpaper is not installed"
      return 1
    fi

    killall hyprpaper 2>/dev/null

    # keep a still frame for hyprlock / static fallback
    [[ -f "$FIXED_JPG" ]] && cp "$FIXED_JPG" "$FIXED_JPG.bak"
    video_frame "$selected_path" "$FIXED_JPG" "1920:1080" 1 || \
      video_frame "$selected_path" "$FIXED_JPG" "1920:1080" 0 || true

    echo "$selected_path" > "$LAST_SELECTED_FILE"

    start_mpvpaper "$selected_path"
    update_wallpaper_theme
    (( silent )) || notify-send "Video Wallpaper Changed" "$selected_name"
  else
    killall mpvpaper 2>/dev/null
    rm -f "$IPC_SOCKET"
    [[ -f "$FIXED_JPG" ]] && cp "$FIXED_JPG" "$FIXED_JPG.bak"

    local mode fit_mode tiled_path
    mode=$(suggest_fit_mode "$selected_path")
    if [[ "$mode" == "tile-candidate" ]]; then
      tiled_path="$CACHE_DIR/tiled_$(basename "$selected_path").png"
      generate_tiled_wallpaper "$selected_path" "$tiled_path"
      convert "$tiled_path" "$FIXED_JPG"
      fit_mode="tile"
    else
      convert "$selected_path" "$FIXED_JPG"
      fit_mode="cover"
    fi

    echo "$selected_path" > "$LAST_SELECTED_FILE"

    cat > "$HYPRPAPER_CONF" <<EOF
wallpaper {
    monitor =
    path = $FIXED_JPG
    fit_mode = $fit_mode
}
splash = false
EOF

    killall hyprpaper 2>/dev/null
    setsid -f hyprpaper </dev/null >/dev/null 2>&1
    update_wallpaper_theme
    (( silent )) || notify-send "Wallpaper Changed" "$selected_name"
  fi
}

# ── sort mode ───────────────────────────────────────────────────────────
if [[ "${1:-}" == "--sort" ]]; then
  mapfile -t images < <(
    find "$WALLPAPER_DIR" -maxdepth 1 -type f \
      \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" \
      -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.tiff" -o -iname "*.tif" \
      -o -iname "*.mp4" -o -iname "*.mkv" -o -iname "*.webm" -o -iname "*.mov" \
      -o -iname "*.m4v" -o -iname "*.avi" \) \
      ! -iname "wallpaper.*" -printf '%f\n' | sort
  )

  count=${#images[@]}
  if [[ $count -eq 0 ]]; then
    echo "No wallpaper files found."
    exit 0
  fi

  width=1
  [[ $count -ge 10 ]] && width=2
  [[ $count -ge 100 ]] && width=3

  for i in "${!images[@]}"; do
    file="${images[$i]}"
    ext="${file##*.}"
    ext_lower=$(echo "$ext" | tr '[:upper:]' '[:lower:]')
    [[ "$ext_lower" == "jpeg" ]] && ext_lower="jpg"

    new_name="$(printf "%0${width}d" $((i + 1))).${ext_lower}"

    [[ "$file" == "$new_name" ]] && continue
    [[ -e "$WALLPAPER_DIR/$new_name" ]] && { echo "  Skip: '$new_name' exists"; continue; }

    mv -- "$WALLPAPER_DIR/$file" "$WALLPAPER_DIR/$new_name"
    echo "  '$file' -> '$new_name'"
  done

  rm -rf "$CACHE_DIR"
  echo "Done. Thumbnails cleared."
  exit 0
fi

# ── preflight ───────────────────────────────────────────────────────────
mkdir -p "$WALLPAPER_DIR" "$CACHE_DIR" "$(dirname "$HYPRPAPER_CONF")"

# ── toggle video wallpaper sound ────────────────────────────────────────
if [[ "${1:-}" == "--toggle-sound" ]]; then
  toggle_wallpaper_sound
  exit 0
fi

# ── restore mode (called from Hyprland autostart) ────────────────────────
if [[ "${1:-}" == "--restore" ]]; then
  if [[ -f "$LAST_SELECTED_FILE" ]]; then
    last_path=$(<"$LAST_SELECTED_FILE")
    if [[ -n "$last_path" && -f "$last_path" ]]; then
      if apply_wallpaper "$last_path" 1; then
        exit 0
      fi
    fi
  fi

  # no valid last wallpaper: fall back to static hyprpaper
  killall mpvpaper 2>/dev/null
  rm -f "$IPC_SOCKET"
  killall hyprpaper 2>/dev/null
  setsid -f hyprpaper </dev/null >/dev/null 2>&1
  update_wallpaper_theme
  exit 0
fi

# build file list once
mapfile -t files < <(
  find "$WALLPAPER_DIR" -maxdepth 1 -type f \
    \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \
    -o -iname "*.mp4" -o -iname "*.mkv" -o -iname "*.webm" -o -iname "*.mov" \
    -o -iname "*.m4v" -o -iname "*.avi" \) \
    ! -iname "wallpaper.jpg" -printf '%f\n' | sort
)

# ── thumbnail helpers ───────────────────────────────────────────────────
needs_thumb() {
  local src="$1" dst="$2"
  [[ ! -f "$dst" ]] || [[ "$src" -nt "$dst" ]]
}

# fast placeholder for the selector grid
make_placeholder() {
  local src="$1" dst="$2"
  make_square_thumb "$src" "$dst" 300
}

# full quality for cache
make_thumb() {
  local src="$1" dst="$2"
  make_square_thumb "$src" "$dst" 600
}

run_parallel() {
  local fn="$1"; shift
  local max_jobs=$(nproc) running=0
  for name in "${files[@]}"; do
    local src="$WALLPAPER_DIR/$name" dst="$CACHE_DIR/$name"
    needs_thumb "$src" "$dst" || continue
    "$fn" "$src" "$dst" &
    (( ++running >= max_jobs )) && { wait -n; (( running-- )); }
  done
  wait
}

# ── selector palette from the current wallpaper ─────────────────────────
apply_wallpaper_palette() {
  [[ -f "$FIXED_JPG" ]] || return 0
  command -v python3 >/dev/null 2>&1 || return 0

  local out
  out=$(python3 - "$FIXED_JPG" 2>/dev/null <<'PY'
import colorsys, sys
from PIL import Image

im = Image.open(sys.argv[1]).convert("RGB")
im.thumbnail((160, 160))
q = im.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
pal = q.getpalette()
total = q.width * q.height

candidates = []
for count, idx in q.getcolors():
    r, g, b = pal[idx * 3:idx * 3 + 3]
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    score = (s ** 1.15) * (0.15 + 0.85 * min(count / total * 6, 1.0)) * (1 - min(abs(l - 0.52) * 1.4, 0.9))
    candidates.append((score, h, l, s))
candidates.sort(reverse=True)
_, h, l, s = candidates[0]

if s < 0.12:
    h, s = 0.68, 0.55

def rgb(hue, light, sat):
    r, g, b = colorsys.hls_to_rgb(hue, light, sat)
    return round(r * 255), round(g * 255), round(b * 255)

def hexc(c):
    return "#%02x%02x%02x" % c

def rgba(c, a):
    return "rgba(%d, %d, %d, %.2f)" % (*c, a)

accent_l = max(0.62, min(0.76, l if l > 0.55 else 0.65))
accent_s = max(0.50, min(0.92, s * 1.15))
accent = rgb(h, accent_l, accent_s)
strong = rgb(h, 0.48, min(0.90, accent_s))
panel = rgb(h, 0.075, min(0.38, s * 0.65))

print(f"ROFI_ACCENT={hexc(accent)}")
print(f"ROFI_ACCENT_STRONG={hexc(strong)}")
print(f"ROFI_PANEL_BG={rgba(panel, 0.58)}")
print(f"ROFI_SELECTED_BG={rgba(strong, 0.40)}")
print(f"ROFI_BORDER_SOFT={rgba(accent, 0.22)}")
print(f"ROFI_BORDER_ACTIVE={hexc(accent)}")
print(f"ROFI_SCROLL_HANDLE={rgba(accent, 0.55)}")
PY
) || return 0

  local line
  while IFS= read -r line; do
    [[ "$line" == *=* ]] || continue
    export "${line%%=*}=${line#*=}"
  done <<< "$out"
}

# ── selector blur backing layer ─────────────────────────────────────────
# rofi's layer slides in, so its own blur region slides too. Instead show
# a static overlay strip underneath it (blur enabled by the "wallpaper-blur"
# layer rule); that layer fades in while rofi slides above it.
start_selector_blur() {
  command -v waybar >/dev/null 2>&1 || return 0
  command -v jq >/dev/null 2>&1 || return 0

  local mon_info mon width i
  mon_info=$(hyprctl monitors -j 2>/dev/null |
    jq -r '.[] | select(.focused==true) | "\(.name) \(.width)"' |
    head -n1)
  [[ -n "$mon_info" ]] || return 0
  read -r mon width <<< "$mon_info"

  (( width > 0 )) || return 0

  mkdir -p "$BLUR_HELPER_DIR"
  jq -n --arg mon "$mon" --argjson width "$width" '{
      name: "wallpaper-blur",
      layer: "overlay",
      position: "left",
      width: $width,
      exclusive: false,
      passthrough: true,
      "gtk-layer-shell": true,
      output: [$mon],
      "modules-center": []
    }' > "$BLUR_HELPER_CONF"
  cat > "$BLUR_HELPER_CSS" <<'EOF'
* { font-size: 0; min-height: 0; padding: 0; margin: 0; }
window#waybar { background: rgba(0, 0, 0, 0.01); border: none; border-radius: 0; }
EOF

  waybar -c "$BLUR_HELPER_CONF" -s "$BLUR_HELPER_CSS" </dev/null >/dev/null 2>&1 &
  BLUR_HELPER_PID=$!

  # Wait until it is mapped so it stays below the rofi layer.
  for i in {1..50}; do
    hyprctl layers 2>/dev/null | grep -q 'namespace: wallpaper-blur' && break
    if ! kill -0 "$BLUR_HELPER_PID" 2>/dev/null; then
      BLUR_HELPER_PID=""
      return 0
    fi
    sleep 0.02
  done
}

stop_selector_blur() {
  [[ -n "$BLUR_HELPER_PID" ]] || return 0
  kill "$BLUR_HELPER_PID" 2>/dev/null || true
  wait "$BLUR_HELPER_PID" 2>/dev/null || true
  BLUR_HELPER_PID=""
}

# ── pass 1: fast placeholders so rofi appears instantly ──────────────────
run_parallel make_placeholder

# ── rofi selector ───────────────────────────────────────────────────────
apply_wallpaper_palette
trap stop_selector_blur EXIT
start_selector_blur
selected=$(for name in "${files[@]}"; do
  echo -en "${name}\x00icon\x1f${CACHE_DIR}/${name}\n"
done | rofi -dmenu -theme "$ROFI_THEME" -show-icons)
stop_selector_blur

[[ -z "$selected" ]] && exit 0
selected_path="$WALLPAPER_DIR/$selected"

apply_wallpaper "$selected_path"

# ── pass 2: upgrade placeholders to full quality in background ───────────
run_parallel make_thumb &
disown
