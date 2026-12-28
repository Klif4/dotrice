#!/usr/bin/env bash
# What Hyprland knows, in one JSON object, for Workspaces.qml.
printf '{"rules":%s,"workspaces":%s,"clients":%s,"monitors":%s}' \
    "$(hyprctl workspacerules -j)" "$(hyprctl workspaces -j)" \
    "$(hyprctl clients -j)" "$(hyprctl monitors -j)"
