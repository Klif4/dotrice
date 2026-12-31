#!/bin/bash
# Creates the links from the places Hyprland and the panels read to this folder.
# An existing file is never overwritten: it is renamed to <name>.before-dotrice.
# An existing link is simply replaced.
set -euo pipefail
root="$HOME/.config/dotrice"

link() {
    local source="$root/$1" target="$2"
    [ "$(readlink "$target" || true)" = "$source" ] && { echo "ok      $target"; return; }
    if [ -L "$target" ]; then
        rm "$target"
    elif [ -e "$target" ]; then
        local saved="$target.before-dotrice"
        [ -e "$saved" ] && { echo "stop: $saved already exists" >&2; exit 1; }
        mv "$target" "$saved"
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
    echo "linked  $target"
}

# Hyprland: ML4W links the whole folder to its own, make it a real one first
[ -L "$HOME/.config/hypr" ] && rm "$HOME/.config/hypr"
link hyprland.lua "$HOME/.config/hypr/hyprland.lua"
link panels "$HOME/.config/panels"
# Replaces SwayNC's command, see panels/notifications/swaync-client
link panels/notifications/swaync-client "$HOME/.local/bin/swaync-client"
# Puts the config menu in the launcher
link panels/config/dotrice-settings.desktop "$HOME/.local/share/applications/dotrice-settings.desktop"
# Kitty: ML4W links the whole folder to its own, make it a real one first
[ -L "$HOME/.config/kitty" ] && rm "$HOME/.config/kitty"
link kitty/kitty.conf "$HOME/.config/kitty/kitty.conf"
# GTK apps: same thing. Nautilus keeps its bookmarks in the gtk-3.0 folder, they are not in the repo.
for v in 3 4; do
    [ -L "$HOME/.config/gtk-$v.0" ] && rm "$HOME/.config/gtk-$v.0"
    link gtk/gtk.css "$HOME/.config/gtk-$v.0/gtk.css"
    link "gtk/settings-$v.ini" "$HOME/.config/gtk-$v.0/settings.ini"
done
# Lock screen, and what happens after some inactivity
link hyprland/session/hyprlock.conf "$HOME/.config/hypr/hyprlock.conf"
link hyprland/session/hypridle.conf "$HOME/.config/hypr/hypridle.conf"
# Night light
link panels/control-center/hyprsunset.conf "$HOME/.config/hypr/hyprsunset.conf"
# Qt apps (VLC...)
[ -L "$HOME/.config/qt6ct" ] && rm "$HOME/.config/qt6ct"
link qt/qt6ct.conf "$HOME/.config/qt6ct/qt6ct.conf"
