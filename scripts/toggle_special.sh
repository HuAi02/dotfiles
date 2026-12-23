#!/bin/bash

# Toggle the scratchpad. Waybar hiding is handled automatically by
# special_workspace_waybar.sh, so this works for any way of entering/leaving.

exec hyprctl dispatch 'hl.dsp.workspace.toggle_special("magic")'
