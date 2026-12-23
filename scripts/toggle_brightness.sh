#!/usr/bin/env bash
# Toggle laptop internal display backlight between 0 and its previous level.
# Bound to the Waybar backlight module's on-click.
# Only affects intel_backlight (internal panel); external DDC/CI monitors are untouched.

DEVICE="intel_backlight"
STATE_FILE="${XDG_CACHE_HOME:-$HOME/.cache}/internal-brightness"

current=$(brightnessctl -d "$DEVICE" g)
max=$(brightnessctl -d "$DEVICE" m)

if [ "$current" -gt 0 ]; then
  # Remember the current level, then turn the backlight off
  printf '%s\n' "$current" > "$STATE_FILE"
  brightnessctl -d "$DEVICE" s 0 -q
else
  # Backlight is off; restore the saved level (default to 40% if unknown)
  saved=$(cat "$STATE_FILE" 2>/dev/null)
  if ! [[ "$saved" =~ ^[0-9]+$ ]] || [ "$saved" -le 0 ] || [ "$saved" -gt "$max" ]; then
    saved=$((max * 40 / 100))
  fi
  brightnessctl -d "$DEVICE" s "$saved" -q
fi
