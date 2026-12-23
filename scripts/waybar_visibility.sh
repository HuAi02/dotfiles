#!/usr/bin/env bash
# Absolute show/hide control for Waybar.
#
# Requires in the bar config:
#   "on-sigusr1": "hide"
#   "on-sigusr2": "show"
#
# Usage: waybar_visibility.sh [hide|show|toggle|state]
# "state" prints "hidden" or "visible" (tracked via the PID that was hidden, so
# a Waybar restart is treated as visible).

set -u

STATE="${XDG_RUNTIME_DIR:-/tmp}/waybar.hidden"

pids() { pgrep -x waybar 2>/dev/null || true; }

send() {
  local sig="$1" pid
  for pid in $(pids); do
    kill -s "$sig" "$pid" 2>/dev/null || true
  done
}

is_hidden() {
  local cur stored
  cur=$(pids)
  stored=$(cat "$STATE" 2>/dev/null || true)
  [ -n "$cur" ] && [ -n "$stored" ] && [ "$cur" = "$stored" ]
}

hide() {
  local cur
  cur=$(pids)
  [ -n "$cur" ] || { rm -f "$STATE"; return 0; }
  send USR1
  printf '%s\n' "$cur" > "$STATE"
}

show() {
  [ -n "$(pids)" ] || { rm -f "$STATE"; return 0; }
  send USR2
  rm -f "$STATE"
}

case "${1:-toggle}" in
  hide)   hide ;;
  show)   show ;;
  toggle) if is_hidden; then show; else hide; fi ;;
  state)  if is_hidden; then echo hidden; else echo visible; fi ;;
  *)
    echo "usage: $0 [hide|show|toggle|state]" >&2
    exit 1
    ;;
esac
