#!/usr/bin/env bash
# System updates (Fedora and Flatpak).
#   updates.sh count    -> number of Fedora updates, nothing if it could not be checked
#   updates.sh install  -> installs them, in a terminal

case "${1:-}" in
    count)
        list=$(dnf check-update -q 2>/dev/null)
        case $? in
            0) echo 0 ;;
            100) sed '/^Obsoleting/,$d' <<<"$list" | grep -cE '^\S+\.\S+ +\S+ +\S+' ;; # 100 = updates available
            *) exit 1 ;;
        esac
        ;;
    install)
        sleep 0.5 # the window takes its final size
        clear
        figlet -f smslant "Updates"
        echo
        gum confirm --selected.background="#c0c6d5" --selected.foreground="#2a313c" --prompt.foreground="#e4e2e3" \
            "DO YOU WANT TO START THE UPDATE NOW?" || exit 0
        echo ":: Fedora"
        sudo dnf upgrade
        echo
        echo ":: Flatpak"
        flatpak update
        echo
        read -rp ":: Done. Press ENTER to close."
        ;;
    *) echo "usage: updates.sh count | install" >&2; exit 2 ;;
esac
