#!/usr/bin/env bash
# Backend of the screenshot panel (shell.qml), on top of grimblast.
#   shot.sh take area|output|screen copy|save|copysave|edit
#   shot.sh editor      -> name of the image editor, "!" in front if not installed
#
# Folder, file name and editor come from the ML4W settings (~/.config/ml4w/settings).

set -euo pipefail
settings="$HOME/.config/ml4w/settings"

setting() { # $1 = file, $2 = default
    if [[ -s $settings/$1 ]]; then cat "$settings/$1"; else printf '%s' "$2"; fi
}
editor=$(setting screenshot-editor "")

case "${1:-}" in
    editor)
        command -v "${editor%% *}" >/dev/null 2>&1 || printf '!'
        printf '%s' "${editor%% *}"
        exit 0
        ;;
    take) ;;
    *) echo "usage: shot.sh take TARGET ACTION | editor" >&2; exit 2 ;;
esac

target=${2:-} action=${3:-}
[[ $target =~ ^(area|output|screen)$ && $action =~ ^(copy|save|copysave|edit)$ ]] || exit 2

# These settings may contain ~ and $(date ...), as in the ML4W script
eval "folder=$(setting screenshot-folder "$HOME/Pictures")"
eval "name=$(setting screenshot-filename 'screenshot_$(date +%Y%m%d_%H%M%S).png')"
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
