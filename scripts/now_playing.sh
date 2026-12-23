#!/bin/bash
# Now-playing line for hyprlock. Prints nothing when no track is active.

title=$(playerctl metadata title 2>/dev/null) || exit 0
[[ -n "$title" ]] || exit 0
artist=$(playerctl metadata artist 2>/dev/null)

if [[ -n "$artist" ]]; then
  output="♫ $title — $artist"
else
  output="♫ $title"
fi

printf '%s' "$output" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
