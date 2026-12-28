#!/usr/bin/env bash
# Choisit la sortie son et le micro pour tout le système (rofi).
# Une seule liste : 🔊 = sorties, 🎤 = micros, ● = actuel.
#
# Avec l'annulation d'écho (~/.config/pipewire/pipewire.conf.d/echo-cancel.conf) :
#   les applis restent sur le micro / la sortie virtuels (par défaut),
#   et on change seulement le vrai périphérique branché derrière le filtre.
# Sans le filtre : comportement classique (défaut système + flux déplacés).
# Ancienne version : audio-switch.sh.bak-before-aec

set -euo pipefail

AEC_SOURCE="echo-cancel-source"
AEC_SINK="echo-cancel-sink"
AEC_CAPTURE="capture.echo-cancel"    # entrée du filtre (vrai micro)
AEC_PLAYBACK="playback.echo-cancel"  # renvoi du filtre (vraie sortie)

# Index d'un flux par son node.name (vide si absent)
stream_index() { # $1 = source-outputs|sink-inputs, $2 = node.name
    pactl -f json list "$1" 2>/dev/null |
        jq -r --arg n "$2" '[.[] | select(.properties."node.name" == $n)][0].index // empty'
}
# Nom du périphérique sur lequel est branché ce flux
stream_device() { # $1 = source-outputs|sink-inputs, $2 = index
    local list=sources field=source
    [[ $1 == sink-inputs ]] && list=sinks field=sink
    local dev
    dev=$(pactl -f json list "$1" 2>/dev/null |
        jq -r --argjson i "$2" --arg f "$field" '.[] | select(.index == $i) | .[$f]')
    pactl -f json list "$list" 2>/dev/null |
        jq -r --argjson d "$dev" '.[] | select(.index == $d) | .name'
}

capture_idx=$(stream_index source-outputs "$AEC_CAPTURE")
playback_idx=$(stream_index sink-inputs "$AEC_PLAYBACK")
aec=false
[[ -n $capture_idx && -n $playback_idx ]] && aec=true

if $aec; then
    current_source=$(stream_device source-outputs "$capture_idx")
    current_sink=$(stream_device sink-inputs "$playback_idx")
else
    current_source=$(pactl get-default-source)
    current_sink=$(pactl get-default-sink)
fi

# type<TAB>nom<TAB>description : vrais périphériques uniquement
# (ni .monitor, ni périphériques virtuels du filtre, ni ports « not available »
#  comme la prise casque fantôme ou les HDMI débranchés)
jq_devices='.[]
    | select(.name | endswith(".monitor") | not)
    | select(.name | startswith("echo-cancel") | not)
    | .active_port as $ap
    | select($ap == null
             or ([.ports[]? | select(.name == $ap and .availability == "not available")] | length == 0))
    | "\($kind)\t\(.name)\t\(.description // .name)"'
devices=$(
    pactl -f json list sinks   2>/dev/null | jq -r --arg kind sink   "$jq_devices"
    pactl -f json list sources 2>/dev/null | jq -r --arg kind source "$jq_devices"
)

menu=$(while IFS=$'\t' read -r kind name desc; do
    if [[ $kind == sink ]]; then icon="🔊"; cur=$current_sink; else icon="🎤"; cur=$current_source; fi
    [[ $name == "$cur" ]] && mark="●" || mark="  "
    printf '%s %s  %s\n' "$mark" "$icon" "$desc"
done <<<"$devices")

prompt="Son"
$aec && prompt="Son (anti-écho)"
choice=$(rofi -dmenu -i -p "$prompt" -format i \
    -config ~/.config/rofi/config-compact.rasi <<<"$menu") || exit 0
[[ -z $choice ]] && exit 0

IFS=$'\t' read -r kind name desc < <(sed -n "$((choice + 1))p" <<<"$devices")

if $aec; then
    # Les applis restent sur les virtuels : on ne déplace que le filtre
    if [[ $kind == sink ]]; then
        pactl move-sink-input "$playback_idx" "$name"
        # Le volume se règle sur la sortie virtuelle (touches volume) :
        # la vraie sortie reste à fond, sinon elle bride le niveau.
        pactl set-sink-volume "$name" 100%
        pactl set-default-sink "$AEC_SINK"
        target=$AEC_SINK; own=$AEC_PLAYBACK; streams=sink-inputs; move=move-sink-input
        msg="Sortie : $desc"
    else
        pactl move-source-output "$capture_idx" "$name"
        pactl set-default-source "$AEC_SOURCE"
        target=$AEC_SOURCE; own=$AEC_CAPTURE; streams=source-outputs; move=move-source-output
        msg="Micro : $desc"
    fi
    # Remet sur le filtre les applis qui l'auraient contourné
    # (sauf le flux du filtre lui-même et les vu-mètres de pavucontrol)
    for id in $(pactl -f json list "$streams" 2>/dev/null | jq -r --arg own "$own" '.[]
            | select(.properties."node.name" != $own)
            | select((.properties."application.id" // "") != "org.PulseAudio.pavucontrol")
            | .index'); do
        pactl "$move" "$id" "$target" 2>/dev/null || true
    done
    msg="$msg (anti-écho)"
else
    if [[ $kind == sink ]]; then
        pactl set-default-sink "$name"
        for id in $(pactl list short sink-inputs | cut -f1); do
            pactl move-sink-input "$id" "$name" 2>/dev/null || true
        done
        msg="Sortie : $desc"
    else
        pactl set-default-source "$name"
        for id in $(pactl list short source-outputs | cut -f1); do
            pactl move-source-output "$id" "$name" 2>/dev/null || true
        done
        msg="Micro : $desc"
    fi
fi

command -v notify-send >/dev/null && notify-send -a "Son" -t 2000 "$msg" || true
