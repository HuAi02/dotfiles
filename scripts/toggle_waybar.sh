#!/bin/bash

# Toggle Waybar visibility using absolute hide/show signals, so it can never
# desync from other visibility changes (special workspace, etc.).

exec "$(cd "$(dirname "$(readlink -f "$0")")" && pwd)/waybar_visibility.sh" toggle
