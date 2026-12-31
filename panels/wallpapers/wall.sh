#!/usr/bin/env bash
# Backend of the wallpaper panel, on top of awww.
#   wall.sh list          -> image paths of the wallpaper folder
#   wall.sh effects       -> effect names
#   wall.sh apply PATH [OPTIONS]  -> set this wallpaper
#   wall.sh random [OPTIONS]      -> set a random one
#   wall.sh restore       -> at login: the current one, on the screens that show nothing
#   wall.sh effect NAME   -> choose an effect and apply it to the current wallpaper
#   wall.sh folder PATH      -> save the wallpaper folder
#   wall.sh transition NAME  -> save the transition
# Options: --monitor NAME (default: all), --crop-gravity POSITION,
#          --keep-lock-screen (does not change the lock screen's pictures)

set -euo pipefail

# Choices made in the panel (folder, transition, effect, current), and the pictures made
# from the wallpaper: blurred.png (lock screen, Style.qml) and square.png (lock screen)
state="$HOME/.local/state/dotrice/wallpaper"
mkdir -p "$state/effects"

# @config Panels: Wallpaper effects
effects=(
    blackwhite blackwhite-blur blackwhite-brightness40 blackwhite-brightness60 blackwhite-brightness80
    blur1 blur1-brightness40 blur1-brightness60 blur1-brightness80 blur2
    negate negate-brightness40 negate-brightness60 negate-brightness80
)
lock_screen_blur=50x30

effect_args() { # $1 = effect name, sets args for magick
    args=()
    case "$1" in
        blackwhite*) args+=(-set colorspace Gray -separate -evaluate-sequence Mean) ;;
        blur1*) args+=(-blur 50x30) ;;
        blur2) args+=(-blur 10x30) ;;
        negate*) args+=(-negate) ;;
    esac
    case "$1" in
        *-blur) args+=(-blur 50x30) ;;
        *-brightness40) args+=(-brightness-contrast -60%) ;;
        *-brightness60) args+=(-brightness-contrast -40%) ;;
        *-brightness80) args+=(-brightness-contrast -20%) ;;
    esac
}

saved() { cat "$state/$1" 2>/dev/null || printf '%s' "$2"; } # $1 = file, $2 = default

expand() { # ~ and $HOME are allowed in the folder
    local path="${1//\$HOME/$HOME}"
    printf '%s' "${path/#\~/$HOME}"
}

list() {
    [[ -s $state/folder ]] || echo '~/Pictures/Wallpapers' >"$state/folder"
    find -L "$(expand "$(cat "$state/folder")")" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) | sort -f
}

apply() { # PATH [OPTIONS]
    local original="$1" image="$1" effect lock_screen=true
    local options=(--resize crop --transition-type "$(saved transition simple)")
    shift
    [[ -f $original ]] || exit 2
    while (($#)); do
        case "$1" in
            --monitor) options+=(--outputs "$2"); shift 2 ;;
            --crop-gravity) options+=(--crop-gravity "$2"); shift 2 ;;
            --keep-lock-screen) lock_screen=false; shift ;;
            *) exit 2 ;;
        esac
    done

    effect=$(saved effect off)
    if [[ $effect != off ]]; then
        image="$state/effects/$effect-$(basename "$original")"
        if [[ ! $image -nt $original ]]; then
            effect_args "$effect"
            magick "$original" "${args[@]}" "$image" || { rm -f "$image"; exit 1; }
        fi
    fi

    awww img "$image" "${options[@]}"
    printf '%s\n' "$original" >"$state/current"
    if $lock_screen; then
        magick "$image" -resize 75% -blur "$lock_screen_blur" "$state/blurred.png"
        magick "$image" -gravity Center -extent 1:1 "$state/square.png"
    fi
}

case "${1:-}" in
    list) list ;;
    effects) printf '%s\n' off "${effects[@]}" ;;
    apply) apply "${2:-}" "${@:3}" ;;
    random)
        image=$(list | shuf -n 1)
        apply "$image" "${@:2}"
        ;;
    restore)
        [[ -s $state/current ]] || exit 0
        for _ in {1..50}; do awww query &>/dev/null && break; sleep 0.2; done
        sleep 3 # the screens of the dock come a bit later
        awww query | sed -nE 's/^[^:]*: ([^:]+): .*displaying: color.*/\1/p' | while read -r screen; do
            options=(--monitor "$screen")
            # The lock screen has its pictures, except at the very first login
            [[ -s $state/blurred.png && -s $state/square.png ]] && options+=(--keep-lock-screen)
            apply "$(cat "$state/current")" "${options[@]}"
        done
        ;;
    effect)
        [[ " off ${effects[*]} " == *" ${2:-?} "* ]] || exit 2
        printf '%s\n' "$2" >"$state/effect"
        apply "$(cat "$state/current")"
        ;;
    folder)
        [[ -n ${2:-} && -d $(expand "$2") ]] || exit 2
        printf '%s\n' "$2" >"$state/folder"
        ;;
    transition)
        [[ ${2:-} =~ ^(simple|left|right|top|bottom|center|any|random|none)$ ]] || exit 2
        printf '%s\n' "$2" >"$state/transition"
        ;;
    *) echo "usage: wall.sh list | effects | apply PATH | random | restore | effect NAME | folder PATH | transition NAME" >&2; exit 2 ;;
esac
