#!/usr/bin/env bash
# Hide Waybar while any special workspace is visible, restore it afterwards.
#
# Listens to Hyprland's event socket, so it stays correct no matter how the
# special workspace is entered or left (keybind, workspace switch, reload).
# Visibility is absolute (hide/show), so it cannot desync from blind toggling.
#
# Started once per session from hypr/autostart.lua.

set -u

DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
VIS="$DIR/waybar_visibility.sh"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
SOCK="$RUNTIME/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket2.sock"
LOCK="$RUNTIME/special-workspace-waybar.lock"

# One listener per session; duplicates exit immediately (also survives reloads).
exec 9>"$LOCK"
flock -n 9 || exit 0

apply() {
  local count
  count=$(hyprctl monitors -j 2>/dev/null |
    jq '[.[] | .specialWorkspace.name] | map(select(. != "")) | length' 2>/dev/null) || return 0

  case "${count:-0}" in
    '' | *[!0-9]*) return 0 ;;
  esac

  if [ "$count" -gt 0 ]; then
    [ "$("$VIS" state)" = hidden ] || "$VIS" hide
  else
    [ "$("$VIS" state)" = hidden ] && "$VIS" show
  fi
}

sleep 1 # let Waybar finish starting at login
apply

misses=0
while :; do
  if [ ! -S "$SOCK" ]; then
    misses=$((misses + 1))
    [ "$misses" -gt 5 ] && exit 0 # session ended
    sleep 1
    continue
  fi
  misses=0

  while IFS= read -r line; do
    case "$line" in
      activespecial\>\>* | activespecialv2\>\>* | \
        workspace\>\>* | workspacev2\>\>* | \
        focusedmon\>\>* | moveworkspace\>\>* | moveworkspacev2\>\>* | \
        destroyworkspace\>\>*)
        apply
        ;;
    esac
  done < <(nc -U "$SOCK" 2>/dev/null)
  sleep 1 # socket closed (Hyprland restarting); try again
done
