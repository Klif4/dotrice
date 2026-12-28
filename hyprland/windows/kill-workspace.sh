#!/bin/bash
# Ferme les fenêtres du workspace actif.
#   --others : toutes sauf la fenêtre focus (défaut)
#   --all    : toutes
#
# Hyprland 0.55+ : le dispatcher passe par la syntaxe Lua, la forme
# "closewindow address:0x..." n'est plus parsée.

mode="${1:---others}"

ws=$(hyprctl -j activeworkspace | jq -r '.id')
active=$(hyprctl -j activewindow | jq -r '.address // empty')

filter='.[] | select(.workspace.id == $ws)'
[ "$mode" = "--others" ] && filter="$filter | select(.address != \$active)"

hyprctl -j clients \
    | jq -r --argjson ws "$ws" --arg active "$active" "$filter | .address" \
    | while read -r addr; do
          hyprctl dispatch "hl.dsp.window.close({ window = \"address:$addr\" })"
      done
