#!/usr/bin/env bash
# Syncs the git repository of a folder with its remote: note-sync.sh FOLDER [ID]
# Commits everything (like the Obsidian Git plugin), gets the remote changes, pushes.
# Notification when it does not work: the notes are then safe on this computer,
# and leave with the next sync.
# Each step is written in $state, shown by Note.qml. First line: ID STEP TIME LAST
# (commit | pull | push | ok | error; LAST = the step that failed), then the error message.
export GIT_TERMINAL_PROMPT=0 GIT_EDITOR=true LC_ALL=C.UTF-8
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

id=${2:-0}
state=${NOTE_SYNC_STATE:-$HOME/.local/state/panels/note-sync}
mkdir -p "${state%/*}"
last=commit
step() {
    [[ $1 == error ]] || last=$1
    printf '%s %s %s %s\n%s' "$id" "$1" "$(date +%s)" "$last" "$2" > "$state"
}

fail() {
    step error "$1"
    echo "$1" >&2
    notify-send -a "Quick note" -i dialog-warning-symbolic "Note saved, but not synced" "$1"
    exit 1
}

cd "$1" && cd "$(git rev-parse --show-toplevel)" || fail "No git repository in $1"
gitdir=$(git rev-parse --absolute-git-dir)

# One sync at a time: two quick notes in a row wait for each other
exec 9> "$gitdir/note-sync.lock"
flock -w 120 9 || fail "Another sync is still running"

busy() { [[ -d $gitdir/rebase-merge || -d $gitdir/rebase-apply || -e $gitdir/MERGE_HEAD ]]; }
busy && fail "A merge or a rebase is waiting to be finished in the vault"

# Several tries: Obsidian or the phone may change something in the meantime
for try in 1 2 3; do
    ((try > 1)) && sleep 2
    step commit
    out=$(git add -A 2>&1) || continue
    if ! git diff --cached --quiet; then
        out=$(git commit -qm "vault backup: $(date '+%F %T')" 2>&1) || continue
    fi
    step pull
    if ! out=$(git pull -q --rebase 2>&1); then
        if busy; then
            git rebase --abort
            fail "The same note was changed here and on GitHub: to be merged by hand"
        fi
        continue
    fi
    step push
    out=$(git push -q 2>&1) && { step ok; exit 0; }
done
fail "$(grep -v '^$' <<< "$out" | head -n 2)"
