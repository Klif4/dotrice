#!/usr/bin/env bash
# Backend of the wallpaper panel (shell.qml), on top of the ML4W scripts.
#   wall.sh list          -> image paths of the wallpaper folder
#   wall.sh effects       -> effect names
#   wall.sh apply PATH [OPTIONS]  -> set this wallpaper (ml4w-wallpaper options)
#   wall.sh random [OPTIONS]      -> set a random one
#   wall.sh effect NAME   -> choose an effect and apply it to the current wallpaper
#   wall.sh folder PATH      -> save the wallpaper folder
#   wall.sh transition NAME  -> save the transition

set -euo pipefail
export PATH="$HOME/.local/bin:$PATH" # for our swaync-client, see that script
settings="$HOME/.config/ml4w/settings"
effects="$HOME/.config/hypr/effects/wallpaper"
current="$HOME/.cache/ml4w/hyprland-dotfiles/current_wallpaper"
set_wallpaper="$HOME/.config/ml4w/scripts/ml4w-wallpaper"

expand() { # ~ and $HOME are allowed in the setting
    local path="${1//\$HOME/$HOME}"
    printf '%s' "${path/#\~/$HOME}"
}

case "${1:-}" in
    list)
        folder=$(cat "$settings/wallpaper-folder" 2>/dev/null || echo "$HOME/.config/ml4w/wallpapers")
        find -L "$(expand "$folder")" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) | sort -f
        ;;
    effects)
        echo off
        ls "$effects"
        ;;
    apply)
        [[ -f ${2:-} ]] || exit 2
        exec "$set_wallpaper" "${@:2}"
        ;;
    random) exec "$set_wallpaper" --random "${@:2}" ;;
    effect)
        [[ ${2:-} == off || ( -n ${2:-} && $2 != */* && -f $effects/$2 ) ]] || exit 2
        echo "$2" >"$settings/wallpaper-effect"
        exec "$set_wallpaper" "$(cat "$current")"
        ;;
    folder)
        [[ -n ${2:-} && -d $(expand "$2") ]] || exit 2
        printf '%s\n' "$2" >"$settings/wallpaper-folder"
        ;;
    transition)
        [[ ${2:-} =~ ^(simple|left|right|top|bottom|center|any|random|none)$ ]] || exit 2
        printf '%s\n' "$2" >"$settings/wallpaper-transition-effect"
        ;;
    *) echo "usage: wall.sh list | effects | apply PATH | random | effect NAME | folder PATH | transition NAME" >&2; exit 2 ;;
esac
