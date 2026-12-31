#!/bin/bash
# Creates the links from the places Hyprland and the panels read to this folder.
# An existing file is never overwritten: it is renamed to <name>.before-hypr-custom.
# An existing link is simply replaced.
set -euo pipefail
root="$HOME/.config/hypr-custom"

link() {
    local source="$root/$1" target="$2"
    [ "$(readlink "$target" || true)" = "$source" ] && { echo "ok      $target"; return; }
    if [ -L "$target" ]; then
        rm "$target"
    elif [ -e "$target" ]; then
        local saved="$target.before-hypr-custom"
        [ -e "$saved" ] && { echo "stop: $saved already exists" >&2; exit 1; }
        mv "$target" "$saved"
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
    echo "linked  $target"
}

link custom.lua "$HOME/.config/hypr/custom.lua"
link panels "$HOME/.config/panels"
# Replaces SwayNC's command, see panels/notifications/swaync-client
link panels/notifications/swaync-client "$HOME/.local/bin/swaync-client"
# Puts the config menu in the launcher
link panels/config/hypr-custom-settings.desktop "$HOME/.local/share/applications/hypr-custom-settings.desktop"
# Kitty: ML4W links the whole folder to its own, make it a real one first
[ -L "$HOME/.config/kitty" ] && rm "$HOME/.config/kitty"
link kitty/kitty.conf "$HOME/.config/kitty/kitty.conf"
