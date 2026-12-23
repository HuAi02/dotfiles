#!/bin/bash

players=$(playerctl -l 2>/dev/null)

if [ -z "$players" ]; then
    notify-send -u low "Media" "No media players found"
    exit 0
fi

# Pick a playing player if there is one, otherwise the first available player.
target=""
while IFS= read -r p; do
    [ -z "$p" ] && continue
    if [ "$(playerctl -p "$p" status 2>/dev/null)" = "Playing" ]; then
        target="$p"
        break
    fi
done <<< "$players"

if [ -z "$target" ]; then
    target=$(printf '%s\n' "$players" | head -n 1)
fi

status=$(playerctl -p "$target" status 2>/dev/null)

if [ "$status" = "Playing" ]; then
    play_label="󰏤  Pause"
else
    play_label="󰐊  Play"
fi

choice=$(printf "%s\n%s\n%s\n%s\n%s\n" \
    "$play_label" \
    "󰒮  Previous" \
    "󰒭  Next" \
    "󰓛  Stop" \
    "󰀥  Switch player" \
    | walker --dmenu -p "Media")

case "$choice" in
    *"Pause"*|*"Play"*) playerctl -p "$target" play-pause ;;
    *"Previous"*) playerctl -p "$target" previous ;;
    *"Next"*) playerctl -p "$target" next ;;
    *"Stop"*) playerctl -p "$target" stop ;;
    *"Switch player"*) bash ~/dotfiles/scripts/cycle_play.sh ;;
    *) exit 0 ;;
esac
