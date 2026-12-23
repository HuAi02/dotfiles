#!/usr/bin/env bash
# dunst rule script: persist notifications to the history file.
# Called by dunst as: notif-log.sh appname summary body icon urgency
set -uo pipefail

app=${1:-}
summary=${2:-}
body=${3:-}
icon=${4:-}
urgency=${5:-}

# Skip low-urgency noise (volume/brightness/mic OSDs) and replays from the viewer.
[[ "$urgency" == "LOW" ]] && exit 0
[[ "$app" == "Notification History" ]] && exit 0

command -v jq >/dev/null 2>&1 || exit 0

state="${XDG_STATE_HOME:-$HOME/.local/state}"
log="$state/notification-history.jsonl"
mkdir -p "$state"

line=$(jq -cn \
  --argjson ts "$(date +%s)" \
  --arg app "$app" \
  --arg summary "$summary" \
  --arg body "$body" \
  --arg icon "$icon" \
  --arg urgency "$urgency" \
  '{ts: $ts, app: $app, summary: $summary, body: $body, icon: $icon, urgency: $urgency}') || exit 0

exec 9>"$log.lock"
flock -x 9
printf '%s\n' "$line" >>"$log"
if (( $(wc -l <"$log") > 500 )); then
  tail -n 500 "$log" >"$log.tmp" && mv "$log.tmp" "$log"
fi
