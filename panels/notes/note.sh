#!/usr/bin/env bash
# Writes a note in a folder, never over an existing one: note.sh FOLDER TITLE TEXT
# Prints the path of the new file.
dir=$1 title=$2 text=$3
source="Desktop Fedora" # where the note comes from
[[ -d $dir ]] || { echo "Folder not found: $dir" >&2; exit 1; }
set -o noclobber
file="$dir/$title.md" n=2
until { printf -- '---\ncreated: %s\nsource: %s\n---\n\n%s\n' "$(date +%FT%T)" "$source" "$text" > "$file"; } 2>/dev/null; do
    [[ -e $file || -L $file ]] || { echo "Cannot write in $dir" >&2; exit 1; }
    file="$dir/$title $((n++)).md"
done
printf '%s\n' "$file"
