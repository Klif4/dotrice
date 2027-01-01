#!/bin/bash
# Installs everything on a new Fedora. Can be run again: what is already there is kept.
#   install.sh        -> programs, fonts, icons, wallpaper, links
#   install.sh links  -> only the links
#
# Links: from the places Hyprland and the panels read to this folder.
# An existing file is never overwritten: it is renamed to <name>.before-hypr-custom-rice.
# An existing link is simply replaced.
set -euo pipefail
root="$HOME/.config/hypr-custom-rice"
[ -f "$root/install.sh" ] || { echo "stop: this repo has to be in $root" >&2; exit 1; }

# ------------------------------------------------------------- Programs

programs=(
    # Hyprland and its session
    hyprland hyprland-uwsm uwsm hyprlock hypridle hyprsunset hyprshutdown hyprpolkitagent
    hyprland-guiutils qt6-qtwayland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    # Panels, wallpaper, clipboard, screenshots
    quickshell awww cliphist wl-clipboard grimblast grim slurp swappy hyprpicker ImageMagick
    # Sound, screen, network, Bluetooth, notifications
    playerctl brightnessctl pulseaudio-utils network-manager-applet blueman libnotify
    # Apps and commands used by the shortcuts and the panels
    kitty neovim nautilus flatpak qt6ct python3 jq gum figlet
    # Mouse pointer
    bibata-cursor-themes
)

install_programs() {
    echo ":: Programs"
    sudo dnf install -y dnf5-plugins # for "dnf copr"
    sudo dnf copr enable -y lionheartp/Hyprland   # Hyprland, Quickshell, awww...
    sudo dnf copr enable -y peterwu/rendezvous    # Bibata mouse pointer
    sudo dnf install -y "${programs[@]}"
}

# ------------------------------------------------------ Fonts and icons

fonts="$HOME/.local/share/fonts"
icons="$HOME/.local/share/icons"

has_font() { [ -n "$(fc-list "$1" family)" ]; }
download() { curl -fL --retry 3 --progress-bar "$1" -o "$2"; }

install_fonts_and_icons() {
    local tmp name style
    tmp=$(mktemp -d)
    trap "rm -rf '$tmp'" EXIT

    echo ":: Fonts"
    for name in FiraCode JetBrainsMono; do # icons of the panels, terminal
        has_font "$name Nerd Font" && { echo "ok      $name Nerd Font"; continue; }
        download "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/$name.tar.xz" "$tmp/$name.tar.xz"
        mkdir -p "$fonts/$name"
        tar -xJf "$tmp/$name.tar.xz" -C "$fonts/$name"
    done
    if has_font "Fira Sans"; then # text of the panels, GTK apps
        echo "ok      Fira Sans"
    else
        mkdir -p "$tmp/FiraSans" "$fonts/FiraSans"
        for style in Regular Italic Medium SemiBold Bold; do
            download "https://github.com/google/fonts/raw/main/ofl/firasans/FiraSans-$style.ttf" "$tmp/FiraSans/FiraSans-$style.ttf"
        done
        mv "$tmp"/FiraSans/*.ttf "$fonts/FiraSans/"
    fi
    fc-cache -f

    echo ":: Icons"
    if [ -d "$icons/kora" ] || [ -d /usr/share/icons/kora ]; then
        echo "ok      kora"
    else
        download "https://github.com/bikass/kora/archive/refs/heads/master.tar.gz" "$tmp/kora.tar.gz"
        tar -xzf "$tmp/kora.tar.gz" -C "$tmp"
        mkdir -p "$icons"
        mv "$tmp/kora-master/kora" "$icons/kora"
    fi
}

# ----------------------------------------------------------- Wallpaper

# The images shown by the wallpaper panel, with a first one, shown at the first login
install_wallpaper() {
    echo ":: Wallpaper"
    local folder="$HOME/Pictures/Wallpapers" state="$HOME/.local/state/hypr-custom-rice/wallpaper"
    mkdir -p "$folder" "$state"
    if [ -s "$state/current" ]; then
        echo "ok      $(cat "$state/current")"
    else
        cp -n "$root/wallpapers/samurai-mask.jpg" "$folder/"
        echo "$folder/samurai-mask.jpg" >"$state/current"
    fi
}

# --------------------------------------------------------------- Links

link() {
    local source="$1" target="$2"
    [[ $source = /* ]] || source="$root/$source"
    [ "$(readlink "$target" || true)" = "$source" ] && { echo "ok      $target"; return; }
    if [ -L "$target" ]; then
        rm "$target"
    elif [ -e "$target" ]; then
        local saved="$target.before-hypr-custom-rice"
        [ -e "$saved" ] && { echo "stop: $saved already exists" >&2; exit 1; }
        mv "$target" "$saved"
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
    echo "linked  $target"
}

create_links() {
    echo ":: Links"
    # The files made from the settings (settings/*.conf)
    local made="$HOME/.local/state/hypr-custom-rice/settings"
    "$root/settings/apply.py" --write
    link hyprland.lua "$HOME/.config/hypr/hyprland.lua"
    # Puts the config menu in the launcher
    link panels/config/hypr-custom-rice-settings.desktop "$HOME/.local/share/applications/hypr-custom-rice-settings.desktop"
    # Terminal
    link "$made/kitty.conf" "$HOME/.config/kitty/kitty.conf"
    # GTK apps. Nautilus keeps its bookmarks in the gtk-3.0 folder, they are not in the repo.
    for v in 3 4; do
        link "$made/gtk.css" "$HOME/.config/gtk-$v.0/gtk.css"
        link gtk/settings.ini "$HOME/.config/gtk-$v.0/settings.ini"
    done
    # Lock screen, and what happens after some inactivity
    link "$made/hyprlock.conf" "$HOME/.config/hypr/hyprlock.conf"
    link "$made/hypridle.conf" "$HOME/.config/hypr/hypridle.conf"
    # Night light
    link "$made/hyprsunset.conf" "$HOME/.config/hypr/hyprsunset.conf"
    # Qt apps (VLC...)
    link qt/qt6ct.conf "$HOME/.config/qt6ct/qt6ct.conf"
}

# ----------------------------------------------------------------- Run

case "${1:-all}" in
    all)
        install_programs
        install_fonts_and_icons
        install_wallpaper
        create_links
        echo
        echo "Done. Log out and choose \"Hyprland (uwsm-managed)\" on the login screen."
        echo "SUPER + W changes the wallpaper: the images are in ~/Pictures/Wallpapers."
        ;;
    links) create_links ;;
    *) echo "usage: install.sh [links]" >&2; exit 2 ;;
esac
