#!/usr/bin/env bash
# Notifies when the battery gets low, once per level.

# Levels: settings/power.conf, read again each time
settings="$HOME/.local/state/hypr-custom-rice/settings/settings.json"

battery=${1:-$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n 1)}
[[ -n $battery ]] || exit 0

alert() { notify-send -a System -i battery-low-symbolic -u "$1" "Battery low" "Remaining: $level%"; }

sent=100 # last level announced
while true; do
    read -r low critical < <(jq -r '"\(.battery_low) \(.battery_critical)"' "$settings")
    level=$(<"$battery/capacity")
    if [[ $(<"$battery/status") != Discharging ]] || ((level > low)); then
        sent=100
    elif ((level <= critical && sent > critical)); then
        alert critical; sent=$critical
    elif ((level > critical && sent > low)); then
        alert normal; sent=$low
    fi
    sleep "${2:-60}"
done
