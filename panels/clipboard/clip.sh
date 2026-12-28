#!/usr/bin/env bash
# Backend of the clipboard panel (shell.qml), on top of cliphist.
#   clip.sh list        -> "ID<TAB>preview" lines, newest first
#   clip.sh copy ID     -> put the entry back in the clipboard
#   clip.sh delete ID   -> remove the entry from the history
#   clip.sh thumb ID    -> write the image to a file in memory, print its path
#   clip.sh clean       -> remove these files

set -euo pipefail
umask 077
dir="${XDG_RUNTIME_DIR:?}/clipboard-panel" # in memory, never on disk

case "${1:-}" in
    list)  cliphist list | iconv -c -f UTF-8 -t UTF-8 || true; exit 0 ;;
    clean) rm -f -- "$dir"/thumb-* 2>/dev/null || true; exit 0 ;;
    copy | delete | thumb) [[ ${2:-} =~ ^[0-9]+$ ]] || exit 2 ;;
    *) echo "usage: clip.sh list | copy ID | delete ID | thumb ID | clean" >&2; exit 2 ;;
esac

mkdir -p "$dir"
case "$1" in
    copy)
        # Through a file: a missing entry must not empty the clipboard
        tmp=$(mktemp "$dir/copy-XXXXXX")
        trap 'rm -f -- "$tmp"' EXIT
        cliphist decode "$2" >"$tmp"
        [[ -s $tmp ]] || exit 1
        wl-copy <"$tmp" >/dev/null 2>&1
        ;;
    delete) printf '%s\t\n' "$2" | cliphist delete ;;
    thumb)
        [[ -s $dir/thumb-$2 ]] || cliphist decode "$2" >"$dir/thumb-$2"
        printf '%s' "$dir/thumb-$2"
        ;;
esac
