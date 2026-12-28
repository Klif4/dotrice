#!/usr/bin/env bash
# Audio backend of the control center (shell.qml).
#   audio.sh list              -> JSON {aec, devices: [{kind, name, desc, current}]}
#   audio.sh set KIND NAME     -> switch the output (sink) or microphone (source)
#
# Same logic as ~/.config/hypr-custom/hyprland/audio/audio-switch.sh (rofi version):
# with the echo-cancel filter running, apps stay on the virtual devices and only
# the real device behind the filter changes. Without it, the system default
# changes and the running streams are moved.

set -euo pipefail

AEC_SOURCE="echo-cancel-source"
AEC_SINK="echo-cancel-sink"
AEC_CAPTURE="capture.echo-cancel"    # filter input (real microphone)
AEC_PLAYBACK="playback.echo-cancel"  # filter output (real speakers)

stream_index() { # $1 = source-outputs|sink-inputs, $2 = node.name
    pactl -f json list "$1" 2>/dev/null |
        jq -r --arg n "$2" '[.[] | select(.properties."node.name" == $n)][0].index // empty'
}
stream_device() { # $1 = source-outputs|sink-inputs, $2 = index
    local list=sources field=source dev
    [[ $1 == sink-inputs ]] && list=sinks field=sink
    dev=$(pactl -f json list "$1" 2>/dev/null |
        jq -r --argjson i "$2" --arg f "$field" '.[] | select(.index == $i) | .[$f]')
    pactl -f json list "$list" 2>/dev/null |
        jq -r --argjson d "$dev" '.[] | select(.index == $d) | .name'
}

capture_idx=$(stream_index source-outputs "$AEC_CAPTURE")
playback_idx=$(stream_index sink-inputs "$AEC_PLAYBACK")
aec=false
[[ -n $capture_idx && -n $playback_idx ]] && aec=true

list_devices() {
    local current_sink current_source
    if $aec; then
        current_source=$(stream_device source-outputs "$capture_idx")
        current_sink=$(stream_device sink-inputs "$playback_idx")
    else
        current_source=$(pactl get-default-source)
        current_sink=$(pactl get-default-sink)
    fi
    # Real devices only: no monitors, no virtual devices, no unplugged ports
    local filter='[.[]
        | select(.name | endswith(".monitor") | not)
        | select(.name | startswith("echo-cancel") | not)
        | .active_port as $ap
        | select($ap == null
                 or ([.ports[]? | select(.name == $ap and .availability == "not available")] | length == 0))
        | {kind: $kind, name, desc: (.description // .name), current: (.name == $cur)}]'
    {
        pactl -f json list sinks   2>/dev/null | jq --arg kind sink   --arg cur "$current_sink"   "$filter"
        pactl -f json list sources 2>/dev/null | jq --arg kind source --arg cur "$current_source" "$filter"
    } | jq -cs --argjson aec "$aec" '{aec: $aec, devices: add}'
}

set_device() { # $1 = sink|source, $2 = name
    local name=$2 streams move target own=""
    if [[ $1 == sink ]]; then
        streams=sink-inputs move=move-sink-input
    else
        streams=source-outputs move=move-source-output
    fi

    if $aec; then
        if [[ $1 == sink ]]; then
            pactl move-sink-input "$playback_idx" "$name"
            # Volume is set on the virtual output, so the real one stays at 100%
            pactl set-sink-volume "$name" 100%
            pactl set-default-sink "$AEC_SINK"
            target=$AEC_SINK own=$AEC_PLAYBACK
        else
            pactl move-source-output "$capture_idx" "$name"
            pactl set-default-source "$AEC_SOURCE"
            target=$AEC_SOURCE own=$AEC_CAPTURE
        fi
    else
        pactl "set-default-$1" "$name"
        target=$name
    fi

    # Move running apps too (not the filter itself, nor volume meters)
    local id
    for id in $(pactl -f json list "$streams" 2>/dev/null | jq -r --arg own "$own" '.[]
            | select($own == "" or .properties."node.name" != $own)
            | select((.properties."application.id" // "") != "org.PulseAudio.pavucontrol")
            | select((.properties."application.name" // "") != "Quickshell Peak Detect")
            | .index'); do
        pactl "$move" "$id" "$target" 2>/dev/null || true
    done
}

case "${1:-}" in
    list) list_devices ;;
    set)
        [[ ${2:-} == sink || ${2:-} == source ]] && [[ -n ${3:-} ]] || exit 2
        set_device "$2" "$3"
        ;;
    *) echo "usage: audio.sh list | set sink|source NAME" >&2; exit 2 ;;
esac
