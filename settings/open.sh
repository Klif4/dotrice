#!/usr/bin/env bash
# Opens the Settings app, or goes to its window when it is already open.
class=hypr-custom-settings # AppId in shell.qml
if hyprctl clients | grep -q "class: $class$"; then
    exec hyprctl eval "hl.dispatch(hl.dsp.focus({ window = 'class:^($class)\$' }))"
fi
exec quickshell -n -p "$HOME/.config/hypr-custom/settings"
