#!/bin/bash

players=$(playerctl -l 2>/dev/null)
status=$(playerctl status 2>/dev/null)

if [ -z "$players" ] || [ -z "$status" ] || [ "$status" = "No players found" ]; then
    printf '{"text":"󰎈","tooltip":"No media playing","class":"idle","alt":"idle"}\n'
    exit 0
fi

player=$(playerctl metadata --format '{{playerName}}' 2>/dev/null)
title=$(playerctl metadata --format '{{title}}' 2>/dev/null)
artist=$(playerctl metadata --format '{{artist}}' 2>/dev/null)
album=$(playerctl metadata --format '{{album}}' 2>/dev/null)

escape() {
    printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\t/ /g' | tr '\n' ' '
}

title_e=$(escape "$title")
artist_e=$(escape "$artist")
album_e=$(escape "$album")
player_e=$(escape "$player")

tooltip="$title_e"
if [ -n "$artist_e" ]; then
    tooltip="$tooltip\\n$artist_e"
fi
if [ -n "$album_e" ]; then
    tooltip="$tooltip\\n$album_e"
fi
tooltip="$tooltip\\n[$player_e · $status]"

printf '{"text":"󰎈","tooltip":"%s","alt":"media"}\n' "$tooltip"
