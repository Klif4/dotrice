#!/usr/bin/env bash
# Gives settings-3.ini to the apps that read gsettings instead (GTK 4, Flatpak...),
# and its mouse pointer to Hyprland. Runs at login.

file="$(dirname "$(readlink -f "$0")")/settings-3.ini"
get() { sed -n "s/^$1=//p" "$file"; }
set_to() { [[ -n $2 ]] && gsettings set org.gnome.desktop.interface "$1" "$2"; }

set_to gtk-theme "$(get gtk-theme-name)"
set_to icon-theme "$(get gtk-icon-theme-name)"
set_to font-name "$(get gtk-font-name)"
set_to cursor-theme "$(get gtk-cursor-theme-name)"
set_to cursor-size "$(get gtk-cursor-theme-size)"
[[ $(get gtk-application-prefer-dark-theme) =~ ^(1|true)$ ]] && scheme=prefer-dark || scheme=prefer-light
set_to color-scheme "$scheme"

hyprctl setcursor "$(get gtk-cursor-theme-name)" "$(get gtk-cursor-theme-size)"
