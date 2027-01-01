#!/usr/bin/env bash
# Opens a file in nvim at a line, then applies the change. Runs in the terminal.
#   edit.sh <file> <line>
# The panels (.qml) reload by themselves when a file is saved.
file=$1 line=$2
before=$(sha256sum "$file")
nvim "+$line" "+normal! zz" -- "$file"
[ "$before" = "$(sha256sum "$file")" ] && exit

case $file in
*.lua) hyprctl reload >/dev/null ;;
*/gtk/settings.ini) "${file%/*}/apply.sh" >/dev/null ;;
*/keyboard-lights.py)
    pkill -f "/keyboard-lights\.py$"
    sleep 0.3 # it releases its lock
    setsid -f "$file" >/dev/null 2>&1
    ;;
esac
