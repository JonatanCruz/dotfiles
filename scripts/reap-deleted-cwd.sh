#!/usr/bin/env bash

# ==============================================================================
# DOTFILES · REAP DELETED-CWD PROCESSES
# ==============================================================================
# Lists, and with --kill terminates, processes whose working directory was
# deleted: language and dev servers left running after their folder (e.g. a
# worktree) was removed. Dry-run by default.
#
# Contract:
#   - Linux only (reads /proc). Elsewhere it prints one info line and exits 0.
#   - Only processes of the current user. A directory is deleted when its link
#     count is 0, never by the " (deleted)" text: a live folder can carry it.
#   - Processes are grouped in trees. A tree starts at a deleted-cwd process
#     whose parent's cwd is not deleted, or at one that leads its process group
#     on a live terminal. A tree led by such a leader (a shell, an editor, an
#     interactive session) is listed as skipped and never signalled.
#   - The script's own ancestors and helpers are neither listed nor signalled.
#   - --kill asks for confirmation on stdin, then sends SIGTERM to each process
#     of each tree by PID, re-checking right before that its cwd is still
#     deleted. A descendant whose cwd is alive is never signalled.
#   - With nothing to reap it prints "none" and exits 0. Exits 1 only on bad
#     arguments or when a signalled process survives SIGTERM.
#
# Usage:
#   reap-deleted-cwd.sh                     # list
#   reap-deleted-cwd.sh --scope /some/dir   # only folders under that prefix
#   reap-deleted-cwd.sh --kill              # terminate, after confirmation
# ==============================================================================

set -euo pipefail

# Source shared library (portable: resolves symlinks so it works via Stow)
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

# Any process can exit between two reads of /proc. Each read is checked where it
# happens; errexit would abort the whole scan on the first vanished process.
set +e

# ==============================================================================
# ARGUMENT PARSING
# ==============================================================================

SCOPE=""          # folder prefix as given (empty = everywhere)
SCOPE_PREFIX=""   # same prefix without trailing slashes
DO_KILL=false

usage() {
    cat <<'EOF'
reap-deleted-cwd.sh — list or terminate processes whose working directory was deleted

  --scope DIR   Only processes whose deleted folder was under DIR
  --kill        Terminate them (asks for confirmation; default is to list)
  --help        Show this help
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --scope)
            if [[ -z "${2:-}" ]]; then
                print_error "--scope requires a folder prefix"
                exit 1
            fi
            SCOPE="$2"
            SCOPE_PREFIX="$2"
            while [[ "$SCOPE_PREFIX" == */ ]]; do SCOPE_PREFIX="${SCOPE_PREFIX%/}"; done
            shift 2
            ;;
        --kill) DO_KILL=true; shift ;;
        --help|-h) usage; exit 0 ;;
        *) print_error "Unknown argument: $1"; usage; exit 1 ;;
    esac
done

if ! is_linux; then
    print_info "Deleted-cwd detection needs Linux /proc; skipped on ${OS}."
    exit 0
fi

# ==============================================================================
# /proc READERS
# ==============================================================================

# Reads /proc/PID/stat into P_STATE, P_PPID, P_PGRP and P_TTY (tty_nr, 0 = none).
# Fails if the process is gone.
read_stat() {
    local line
    { read -r line < "/proc/$1/stat"; } 2>/dev/null || return 1
    # The command name sits between the first "(" and the last ")" and may hold
    # spaces or parentheses itself.
    read -r P_STATE P_PPID P_PGRP _ P_TTY _ <<< "${line##*) }"
    [[ -n "$P_PPID" ]]
}

proc_alive() {
    read_stat "$1" && [[ "$P_STATE" != Z ]]
}

# Command line of PID, shortened; fails if the process is gone.
proc_cmd() {
    local -a argv=()
    local cmd
    { mapfile -d '' -t argv < "/proc/$1/cmdline"; } 2>/dev/null || return 1
    [[ ${#argv[@]} -gt 0 ]] || return 1
    cmd="${argv[*]}"
    (( ${#cmd} <= 120 )) || cmd="${cmd:0:117}..."
    printf '%s\n' "$cmd"
}

in_scope() {
    [[ -z "$SCOPE" || "$1" == "$SCOPE_PREFIX" || "$1" == "$SCOPE_PREFIX"/* ]]
}

# Prints the cwd of PID, without the kernel's " (deleted)" suffix, when the
# process belongs to this user and that folder is deleted (link count 0).
deleted_cwd() {
    local links dir
    [[ -O "/proc/$1" ]] || return 1
    links="$(stat -L -c %h "/proc/$1/cwd" 2>/dev/null)" || return 1
    [[ "$links" == 0 ]] || return 1
    dir="$(readlink "/proc/$1/cwd" 2>/dev/null)" || return 1
    printf '%s\n' "${dir% (deleted)}"
}

# Prints why PID must be kept, or nothing: it leads its process group on a
# terminal that still exists. Expects read_stat to have just run on PID.
terminal_leader_reason() {
    local pid="$1" tty
    [[ "$P_PGRP" == "$pid" && "$P_TTY" != 0 ]] || return 0
    tty="$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')"
    [[ -n "$tty" && "$tty" != "?" && -e "/dev/$tty" ]] || return 0
    echo "leads its process group on live terminal /dev/$tty"
}

# ==============================================================================
# SELF PROTECTION
# ==============================================================================

# " pid pid … " of this script and every ancestor up to init.
SELF_CHAIN=" "
pid=$$
while read_stat "$pid"; do
    SELF_CHAIN+="$pid "
    [[ "$P_PPID" -gt 1 ]] || break
    pid="$P_PPID"
done

# This script, one of its ancestors, or one of its own helpers (subshells and
# commands it spawned, which inherit its cwd).
self_related() {
    local pid="$1"
    [[ "$SELF_CHAIN" == *" $pid "* ]] && return 0
    while read_stat "$pid" && [[ "$P_PPID" -gt 1 ]]; do
        [[ "$P_PPID" == "$$" ]] && return 0
        pid="$P_PPID"
    done
    return 1
}

# A process this run may signal: deleted cwd in scope, not ours, not a leader
# on a live terminal.
killable() {
    local dir
    dir="$(deleted_cwd "$1")" || return 1
    in_scope "$dir" || return 1
    self_related "$1" && return 1
    read_stat "$1" || return 1
    [[ -z "$(terminal_leader_reason "$1")" ]]
}

# ==============================================================================
# SCAN
# ==============================================================================

declare -a ORDER=()
declare -A DIR=() PARENT=() CMD=() KEEP=() HEAD=()

scan() {
    local links path pid dir cmd
    while read -r links path; do
        [[ "$links" == 0 ]] || continue
        pid="${path#/proc/}"
        pid="${pid%/cwd}"
        [[ -O "/proc/$pid" ]] || continue
        dir="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || continue
        dir="${dir% (deleted)}"
        in_scope "$dir" || continue
        self_related "$pid" && continue
        cmd="$(proc_cmd "$pid")" || continue
        read_stat "$pid" || continue
        DIR[$pid]="$dir"
        PARENT[$pid]="$P_PPID"
        CMD[$pid]="$cmd"
        KEEP[$pid]="$(terminal_leader_reason "$pid")"
        ORDER+=("$pid")
    done < <(stat -L -c '%h %n' /proc/[0-9]*/cwd 2>/dev/null)

    local head
    for pid in "${ORDER[@]}"; do
        head="$pid"
        while [[ -z "${KEEP[$head]}" && -n "${DIR[${PARENT[$head]}]+set}" ]]; do
            head="${PARENT[$head]}"
        done
        HEAD[$pid]="$head"
    done
}

# Members of the tree headed by $1, head first.
tree_members() {
    local pid
    echo "$1"
    for pid in "${ORDER[@]}"; do
        [[ "$pid" != "$1" && "${HEAD[$pid]}" == "$1" ]] && echo "$pid"
    done
}

# ==============================================================================
# TERMINATE
# ==============================================================================

SIGNALLED=()

# SIGTERM to each process of the tree headed by $1. Parents are read before any
# signal: a killed parent's children are re-parented and would leave the tree.
terminate_tree() {
    local head="$1" pid
    local -a pids=()
    local -A ppid_of=()
    while read -r pid; do
        read_stat "$pid" || continue
        pids+=("$pid")
        ppid_of[$pid]="$P_PPID"
    done < <(proc_tree_pids "$head")

    local chain=" "
    for pid in "${pids[@]}"; do
        [[ "$pid" == "$head" || "$chain" == *" ${ppid_of[$pid]} "* ]] || continue
        if ! proc_alive "$pid"; then
            continue
        fi
        if ! killable "$pid"; then
            [[ "$pid" == "$head" ]] && print_info "Keeping PID $pid — no longer a deleted-cwd process"
            continue
        fi
        chain+="$pid "
        if kill -TERM "$pid" 2>/dev/null; then
            print_success "SIGTERM → PID $pid · ${CMD[$pid]:-$(proc_cmd "$pid")}"
            SIGNALLED+=("$pid")
        else
            print_info "PID $pid already exited"
        fi
    done
}

# ==============================================================================
# MAIN
# ==============================================================================

print_row() {
    local indent="$1" pid="$2"
    echo "${indent}• PID $pid · PPID ${PARENT[$pid]} · RSS $(pids_rss_mb "$pid") MB · ${DIR[$pid]} · ${CMD[$pid]}"
}

main() {
    require_command "ps" "ps is required to inspect processes"

    print_header "REAP DELETED-CWD PROCESSES"
    [[ -n "$SCOPE" ]] && print_info "Scope: ${SCOPE}"
    if $DO_KILL; then
        print_warning "Mode: ${BOLD}KILL${NC} — asks before terminating"
    else
        print_info "Mode: list (use --kill to terminate)"
    fi

    print_section "Processes whose working directory was deleted"
    scan

    local -a kept=() heads=() targets=()
    local pid head
    for pid in "${ORDER[@]}"; do
        [[ "${HEAD[$pid]}" == "$pid" ]] || continue
        if [[ -n "${KEEP[$pid]}" ]]; then kept+=("$pid"); else heads+=("$pid"); fi
    done

    if [[ ${#kept[@]} -gt 0 ]]; then
        print_info "Skipping ${BOLD}${#kept[@]}${NC} tree(s) in use:"
        local n
        for head in "${kept[@]}"; do
            n="$(tree_members "$head" | wc -l)"
            echo "    • PID $head · PPID ${PARENT[$head]} · ${DIR[$head]} · ${CMD[$head]} · ${KEEP[$head]} (${n} process(es) kept)"
        done
        echo
    fi

    if [[ ${#heads[@]} -eq 0 ]]; then
        print_success "Processes to reap: none"
        exit 0
    fi

    for head in "${heads[@]}"; do
        while read -r pid; do targets+=("$pid"); done < <(tree_members "$head")
    done
    local total_mb
    total_mb="$(pids_rss_mb "${targets[@]}")"

    print_warning "Found ${BOLD}${#targets[@]}${NC} process(es) in ${#heads[@]} tree(s), RSS ${BOLD}${total_mb} MB${NC} total:"
    for head in "${heads[@]}"; do
        print_row "    " "$head"
        while read -r pid; do
            [[ "$pid" == "$head" ]] || print_row "      " "$pid"
        done < <(tree_members "$head")
    done

    if ! $DO_KILL; then
        echo
        print_info "Nothing killed. Re-run with ${BOLD}--kill${NC} to terminate."
        exit 0
    fi

    echo
    local answer=""
    printf 'Terminate the %s process(es) above? (y/N): ' "${#targets[@]}"
    read -r answer
    echo
    if [[ ! "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]; then
        print_info "Aborted. Nothing killed."
        exit 0
    fi

    print_section "Terminating"
    for head in "${heads[@]}"; do
        terminate_tree "$head"
    done

    # Give processes a moment to exit, then report survivors.
    local -a survivors=()
    local _
    for _ in $(seq 30); do
        survivors=()
        for pid in "${SIGNALLED[@]}"; do
            proc_alive "$pid" && survivors+=("$pid")
        done
        [[ ${#survivors[@]} -eq 0 ]] && break
        sleep 0.1
    done

    echo
    print_success "Sent SIGTERM to ${#SIGNALLED[@]} process(es), ~${total_mb} MB."
    if [[ ${#survivors[@]} -gt 0 ]]; then
        print_warning "Still alive after SIGTERM: PID ${survivors[*]} — re-run, or kill -9 them by hand."
        exit 1
    fi
}

main "$@"
