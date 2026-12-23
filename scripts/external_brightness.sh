#!/usr/bin/env bash
# External monitor brightness via DDC/CI (ddcutil).
# Usage: external_brightness.sh [get|up|down|set VALUE|toggle]
#
# "up"/"down"/"set" update a cache and print the new value immediately, then
# apply the change to the monitor in a background worker. That makes the
# keybind/notification instant while the DDC write (~150ms) happens behind it.
# Rapid repeats are coalesced: the worker always applies the newest value.
#
# toggle uses VCP D6 (power mode): 1 = on, 4 = standby/off.
# DDC keeps responding in standby on the ACER XV270 X1, so it can be woken remotely.

set -u

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
VALUE_FILE="$CACHE_DIR/external-brightness.value"
APPLIED_FILE="$CACHE_DIR/external-brightness.applied"
POWER_FILE="$CACHE_DIR/external-brightness.power"
JSON_FILE="$CACHE_DIR/external-brightness.json"
LOCK="$CACHE_DIR/external-brightness.lock"
WORKER_LOCK="$CACHE_DIR/external-brightness.worker"
BUS="${EXTERNAL_BRIGHTNESS_BUS:-1}"
STEP="${EXTERNAL_BRIGHTNESS_STEP:-5}"

mkdir -p "$CACHE_DIR"

# Fast ddcutil calls: skip display detection with --bus, shorten DDC sleeps.
# Fall back to auto-detection if the cached bus no longer exists.
ddc() {
  ddcutil --bus "$BUS" --sleep-multiplier 0.1 --maxtries 1,1,1 "$@" 2>/dev/null && return 0
  ddcutil --sleep-multiplier 0.1 --maxtries 1,1,1 "$@" 2>/dev/null
}

write_atomic() { # file value
  printf '%s\n' "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"
}

read_value() {
  local v
  if [ -s "$VALUE_FILE" ]; then
    cat "$VALUE_FILE"
    return 0
  fi
  v=$(ddc getvcp 10 --brief | awk '$2 == "10" {print $4; exit}')
  if [ -n "$v" ]; then
    write_atomic "$VALUE_FILE" "$v"
    printf '%s\n' "$v"
    return 0
  fi
  return 1
}

cache_json() { # pct - keep the Waybar module consistent with the optimistic value
  local pct="$1" power json
  power=$(cat "$POWER_FILE" 2>/dev/null || true)
  json=$(render_json "$pct" "$power")
  write_atomic "$JSON_FILE" "$json"
}

render_json() { # pct power
  local pct="$1" power="$2" idx
  local icons=("󰃞" "󰃟" "󰃝" "󰃠")
  if [ -n "$power" ] && [ "$power" != "x01" ]; then
    printf '{"text":"%s\\nOFF","tooltip":"External Brightness: Off"}' "󰃞"
  elif [ -n "$pct" ]; then
    idx=$((pct * 4 / 100))
    [ "$idx" -gt 3 ] && idx=3
    printf '{"text":"%s\\n%02d%%","tooltip":"External Brightness: %02d%%"}' "${icons[$idx]}" "$pct" "$pct"
  else
    printf '{"text":""}'
  fi
}

# Start a single background writer. If one is already running it will notice
# the new cached value and apply it; extra workers exit immediately.
start_worker() {
  (
    flock -n 9 || exit 0
    while :; do
      target=$(cat "$VALUE_FILE" 2>/dev/null) || break
      applied=$(cat "$APPLIED_FILE" 2>/dev/null || true)
      [ "$target" = "$applied" ] && break

      exec 8>"$LOCK"
      flock -w 2 8 || { exec 8>&-; break; }
      if ddc setvcp 10 "$target" >/dev/null 2>&1; then
        write_atomic "$APPLIED_FILE" "$target"
        rc=0
      else
        # Monitor off/unreachable: drop the optimistic value so the next
        # poll repopulates it from the real state.
        rm -f "$VALUE_FILE" "$APPLIED_FILE"
        rc=1
      fi
      flock -u 8
      exec 8>&-
      [ "$rc" -ne 0 ] && break
      sleep 0.02
    done
  ) 9>"$WORKER_LOCK" >/dev/null 2>&1 &
}

refresh() { # caller holds $LOCK
  local out power pct cur applied json worker_active=0
  # If the background writer is mid-flight, its cached value is the newest
  # intent; never let a monitor read race past it.
  if exec 7>"$WORKER_LOCK" 2>/dev/null && ! flock -n 7; then
    worker_active=1
  fi
  exec 7>&- 2>/dev/null || true

  out=$(ddc getvcp d6 10 --brief)
  if [ -z "$out" ]; then
    cat "$JSON_FILE" 2>/dev/null || printf '{"text":""}'
    return 0
  fi

  power=$(awk '$2 == "D6" {print $4; exit}' <<<"$out")
  pct=$(awk '$2 == "10" {print $4; exit}' <<<"$out")

  # Don't clobber a newer optimistic value that the worker hasn't applied yet.
  cur=$(cat "$VALUE_FILE" 2>/dev/null || true)
  applied=$(cat "$APPLIED_FILE" 2>/dev/null || true)
  if [ "$worker_active" -eq 0 ] && [ -n "$pct" ] &&
     { [ -z "$cur" ] || [ "$cur" = "$applied" ]; }; then
    write_atomic "$VALUE_FILE" "$pct"
    write_atomic "$APPLIED_FILE" "$pct"
  elif [ -n "$cur" ]; then
    pct="$cur"
  fi

  [ -n "$power" ] && write_atomic "$POWER_FILE" "$power"

  json=$(render_json "$pct" "$power")
  write_atomic "$JSON_FILE" "$json"
  printf '%s\n' "$json"
}

adjust() { # +N or -N
  local delta="$1" cur new
  cur=$(read_value) || return 1
  new=$((cur + delta))
  [ "$new" -lt 0 ] && new=0
  [ "$new" -gt 100 ] && new=100
  write_atomic "$VALUE_FILE" "$new"
  cache_json "$new"
  start_worker
  printf '%s\n' "$new"
}

case "${1:-get}" in
  get)
    # Refresh from the monitor when possible, otherwise serve the cache.
    if exec 9>"$LOCK" && flock -n 9; then
      refresh
    else
      cat "$JSON_FILE" 2>/dev/null || printf '{"text":""}'
    fi
    ;;
  up)   adjust "+$STEP" ;;
  down) adjust "-$STEP" ;;
  set)
    [ -n "${2:-}" ] || exit 1
    new="$2"
    [ "$new" -lt 0 ] && new=0
    [ "$new" -gt 100 ] && new=100
    write_atomic "$VALUE_FILE" "$new"
    cache_json "$new"
    start_worker
    printf '%s\n' "$new"
    ;;
  toggle)
    exec 8>"$LOCK"
    flock -w 2 8 || exit 1
    state=$(ddc getvcp d6 --brief | awk '$2 == "D6" {print $4; exit}')
    if [ "$state" = "x01" ]; then
      ddc setvcp d6 4 >/dev/null 2>&1
    else
      ddc setvcp d6 1 >/dev/null 2>&1
    fi
    flock -u 8
    rm -f "$JSON_FILE"
    ;;
esac
