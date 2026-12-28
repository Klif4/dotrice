#!/bin/bash
# Creates the links from the places Hyprland and the panels read to this folder.
# An existing file is never overwritten: it is renamed to <name>.before-hypr-custom.
set -euo pipefail
root="$HOME/hypr-custom"

link() {
    local source="$root/$1" target="$2"
    [ "$(readlink "$target" || true)" = "$source" ] && { echo "ok      $target"; return; }
    if [ -e "$target" ] || [ -L "$target" ]; then
        local saved="$target.before-hypr-custom"
        [ -e "$saved" ] && { echo "stop: $saved already exists" >&2; exit 1; }
        mv "$target" "$saved"
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
    echo "linked  $target"
}

link custom.lua "$HOME/.config/hypr/custom.lua"
# Fallback of SUPER + A, still called at this path by the panels
link hyprland/audio/audio-switch.sh "$HOME/.config/hypr/custom-scripts/audio-switch.sh"
