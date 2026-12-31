#!/usr/bin/env bash
# Keeps the last image of windows, for Workspaces.qml: Hyprland cannot capture
# a window that is entirely off the screen (scrolling layout).
#   snapshots.sh <address>...
# In memory only (XDG_RUNTIME_DIR), and deleted once the window is closed.
dir="$XDG_RUNTIME_DIR/workspaces-panel"
mkdir -p -m 700 "$dir"
declare -A ids
while read -r address id; do
    ids[$address]=$id
done < <(hyprctl clients -j | jq -r '.[] | "\(.address) \(.stableId)"')
[ ${#ids[@]} -gt 0 ] || exit 0

for file in "$dir"/0x*.jpg; do
    [ -e "$file" ] || continue
    address=$(basename "$file" .jpg)
    [ -n "${ids[$address]}" ] || rm -f "$file"
done
for address in "$@"; do
    [ -n "${ids[$address]}" ] || continue
    # Off the screen, grim crashes: the previous image stays. --core=1: no crash report
    if timeout 2 prlimit --core=1 grim -T "${ids[$address]}" -t jpeg "$dir/$address.tmp" 2>/dev/null; then
        mv "$dir/$address.tmp" "$dir/$address.jpg"
    else
        rm -f "$dir/$address.tmp"
    fi
done
exit 0
