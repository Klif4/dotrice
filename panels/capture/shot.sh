#!/usr/bin/env bash
# Backend of the screenshot panel (shell.qml), on top of grimblast and hyprpicker.
#   shot.sh take area|output|screen copy|save|copysave|edit
#   shot.sh color       -> pick a color on the screen, copied as #rrggbb
#   shot.sh editor      -> name of the image editor, "!" in front if not installed

set -euo pipefail

# Screenshot files
folder="$HOME/Pictures"
name="screenshot_$(date +%Y%m%d_%H%M%S).jpg" # .jpg or .png
editor="swappy -f"

case "${1:-}" in
    editor)
        command -v "${editor%% *}" >/dev/null 2>&1 || printf '!'
        printf '%s' "${editor%% *}"
        exit 0
        ;;
    color)
        color=$(hyprpicker --no-fancy --format=hex | grep -oE '#[0-9A-Fa-f]{6}' | tail -n 1) || exit 0 # cancelled
        wl-copy -- "$color"
        notify-send "Color copied" "$color"
        exit 0
        ;;
    take) ;;
    *) echo "usage: shot.sh take TARGET ACTION | color | editor" >&2; exit 2 ;;
esac

target=${2:-} action=${3:-}
[[ $target =~ ^(area|output|screen)$ && $action =~ ^(copy|save|copysave|edit)$ ]] || exit 2

mkdir -p "$folder"

format=png
if [[ $action == save || $action == edit ]]; then
    case "${name##*.}" in
        jpg | jpeg) format=jpeg ;;
        ppm) format=ppm ;;
    esac
fi
# The clipboard needs PNG: the file then gets the matching extension
[[ $format == png ]] && name="${name%.*}.png"

export GRIMBLAST_EDITOR="$editor"
args=(--notify --filetype "$format")
[[ $target == area ]] && args+=(--freeze)
exec grimblast "${args[@]}" "$action" "$target" "$folder/$name"
