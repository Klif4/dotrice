#!/usr/bin/env bash
# Backend of the vaults list (VaultList.qml).
#   vaults.sh list          -> JSON: [{name, id}], last opened first; id is empty
#                              when Obsidian has never opened the vault
#   vaults.sh open ID NAME  -> focus the window of the vault, or open it in Obsidian
#   vaults.sh status        -> compare each vault with its last known GitHub state
#   vaults.sh fetch         -> same, after asking GitHub
#   vaults.sh sync [NAME…]  -> commit everything, pull (rebase), push; all the vaults by default
# The last three print one JSON line per vault, as soon as it is ready:
#   {name, state: synced | unsynced | error, message}
# sync also prints {name, step: commit | pull | push} when a step starts.
# Vaults without a git repo, or without an "origin" remote, are left out.
set -euo pipefail

root="${VAULTS_ROOT:-$HOME/Work/Obsidian}"
registry="$HOME/.var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json"

# Never wait for a password or a dead network
export GIT_TERMINAL_PROMPT=0 GIT_EDITOR=true
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=10}"

report() { jq -nc --arg name "${PWD##*/}" --arg state "$1" --arg message "${2:-}" '$ARGS.named'; }

step() { jq -nc --arg name "${PWD##*/}" --arg step "$1" '$ARGS.named'; }

fetch() { timeout 60 git fetch -q origin 2>/dev/null; }

# A merge or a rebase was left half done: do not touch it
unfinished() {
    local dir
    dir=$(git rev-parse --absolute-git-dir)
    [[ -e $dir/MERGE_HEAD || -e $dir/CHERRY_PICK_HEAD || -e $dir/REVERT_HEAD ||
       -d $dir/rebase-merge || -d $dir/rebase-apply || -n $(git ls-files -u) ]]
}

vault_status() {
    local changes ahead behind
    if unfinished; then report error "merge or rebase to finish by hand"; return; fi
    if ! git symbolic-ref -q HEAD >/dev/null; then report error "not on a branch"; return; fi
    changes=$(git --no-optional-locks status --porcelain 2>/dev/null) || { report error "git status failed"; return; }
    if ! git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then report unsynced; return; fi
    read -r ahead behind < <(git rev-list --left-right --count 'HEAD...@{u}')
    if ((ahead && behind)) && ! git merge-tree --write-tree HEAD '@{u}' >/dev/null 2>&1; then
        report error "conflict with GitHub, to fix by hand"
    elif [[ -n $changes ]] || ((ahead || behind)); then
        report unsynced
    else
        report synced
    fi
}

vault_fetch() {
    if fetch; then vault_status; else report error "GitHub unreachable"; fi
}

vault_sync() {
    step commit
    if unfinished; then report error "merge or rebase to finish by hand"; return; fi
    if ! git symbolic-ref -q HEAD >/dev/null; then report error "not on a branch"; return; fi
    if [[ -n $(git status --porcelain) ]]; then
        { git add -A && git commit -qm "vault backup: $(date '+%F %T')"; } >/dev/null 2>&1 ||
            { report error "commit failed"; return; }
    fi
    step pull
    fetch || { report error "GitHub unreachable"; return; }
    if git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
        if (($(git rev-list --count 'HEAD..@{u}'))) && ! git rebase -q '@{u}' >/dev/null 2>&1; then
            if unfinished; then
                git rebase --abort >/dev/null 2>&1 || { report error "rebase to finish by hand"; return; }
                report error "conflict with GitHub, to fix by hand"
            else
                report error "pull failed"
            fi
            return
        fi
        step push
        if (($(git rev-list --count '@{u}..HEAD'))); then
            timeout 60 git push -q origin "HEAD:$(git rev-parse --abbrev-ref '@{u}' | cut -d/ -f2-)" >/dev/null 2>&1 ||
                { report error "push failed"; return; }
        fi
    else
        step push
        timeout 60 git push -qu origin HEAD >/dev/null 2>&1 || { report error "push failed"; return; }
    fi
    vault_status
}

# each_repo FUNCTION [NAME…]: run it in these vaults (default: all) that have a repo, all at once
each_repo() {
    local dir run=$1
    shift
    for dir in "$root"/*/; do
        [[ -d $dir.obsidian && -e $dir.git ]] || continue
        (($#)) && [[ $(printf '%s\n' "$@" | grep -cFx -- "$(basename "$dir")") == 0 ]] && continue
        (
            cd "$dir"
            git remote get-url origin >/dev/null 2>&1 || exit 0
            if [[ $run != vault_status ]]; then # one at a time per vault, quick notes included (note-sync.sh)
                exec 9>"$(git rev-parse --absolute-git-dir)/note-sync.lock"
                flock 9
            fi
            "$run"
        ) &
    done
    wait
}

case "${1:-}" in
    status | fetch | sync) each_repo "vault_$1" "${@:2}" ;;
    list)
        known=$(jq -c '.vaults // {}' "$registry" 2>/dev/null) || known='{}'
        for dir in "$root"/*/; do
            [[ -d $dir.obsidian ]] && printf '%s\0' "${dir%/}"
        done | jq -Rsc --argjson known "${known:-"{}"}" '
            ($known | to_entries | map({key: .value.path, value: {id: .key, ts: .value.ts}}) | from_entries) as $byPath
            | split("\u0000") | map(select(. != "")
                | {name: (split("/") | last), id: ($byPath[.].id // ""), ts: ($byPath[.].ts // 0)})
            | sort_by([-.ts, (.name | ascii_downcase)]) | map({name, id})'
        ;;
    open)
        [[ ${2:-} =~ ^[0-9a-f]+$ && -n ${3:-} ]] || exit 2
        # Window title: "<note> - <vault> - Obsidian <version>"
        address=$(hyprctl clients -j | jq -r --arg name "$3" '
            [.[] | select(.class | test("obsidian"; "i"))
                 | select(" - " + .title | contains(" - " + $name + " - Obsidian"))][0].address // ""')
        if [[ -n $address ]]; then
            hyprctl dispatch "hl.dsp.focus({ window = \"address:$address\" })" >/dev/null
        else
            gtk-launch md.obsidian.Obsidian.desktop "obsidian://open?vault=$2"
        fi
        ;;
    *) echo "usage: vaults.sh list | open ID NAME | status | fetch | sync [NAME…]" >&2; exit 2 ;;
esac
