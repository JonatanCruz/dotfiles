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
#   - Refuses to run as root.
#   - Only processes of the current user. A directory is deleted when its link
#     count is 0, never by the " (deleted)" text: a live folder can carry it.
#   - Processes are grouped in trees: a deleted-cwd process with no deleted-cwd
#     ancestor, plus all its descendants. A whole tree is listed as skipped,
#     with its reason, and never signalled when any process in it leads its
#     process group on a live terminal, works in a live folder, works in a
#     deleted folder whose path exists again ("recreada") or outside the scope,
#     or belongs to another user.
#   - The script's own ancestors and helpers are neither listed nor signalled.
#   - --kill needs stdin and stdout on a terminal and asks for confirmation
#     there. It then sends SIGTERM only to the processes it listed, by PID, and
#     only if each still has the start time seen when listing, a deleted cwd in
#     scope, and is not the script's. Processes born after the listing are
#     never signalled.
#   - With nothing to reap it prints "none" and exits 0. Exits 1 on bad
#     arguments, as root, on --kill without a terminal, or when a signalled
#     process survives SIGTERM.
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
  --kill        Terminate them (asks for confirmation on a terminal; default is to list)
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

if [[ "$EUID" -eq 0 ]]; then
    print_error "Refusing to run as root: run it as the user whose processes it should reap"
    exit 1
fi

if ! is_linux; then
    print_info "Deleted-cwd detection needs Linux /proc; skipped on ${OS}."
    exit 0
fi

# ==============================================================================
# /proc READERS
# ==============================================================================

# Reads /proc/PID/stat into P_STATE, P_PPID, P_PGRP, P_TTY (tty_nr, 0 = none)
# and P_START (start time, field 22). Fails if the process is gone.
read_stat() {
    local line
    local -a f=()
    { read -r line < "/proc/$1/stat"; } 2>/dev/null || return 1
    # The command name sits between the first "(" and the last ")" and may hold
    # spaces or parentheses itself; f[0] is field 3.
    read -r -a f <<< "${line##*) }"
    P_STATE="${f[0]:-}" P_PPID="${f[1]:-}" P_PGRP="${f[2]:-}" P_TTY="${f[4]:-}" P_START="${f[19]:-}"
    [[ -n "$P_START" ]]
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

# ==============================================================================
# SCAN
# ==============================================================================

declare -a ORDER=() ROOTS=()
declare -A DIR=() PARENT=() CMD=() START=() KEEP=() MEMBERS=() CLAIMED=()

# Inspects PID as a member of a tree: sets M_DIR, M_CMD and M_START, and
# M_REASON when the member keeps its whole tree alive. Fails if it is gone.
inspect_member() {
    local pid="$1" links
    M_DIR="" M_CMD="" M_START="" M_REASON=""
    proc_alive "$pid" || return 1
    M_START="$P_START"
    M_CMD="$(proc_cmd "$pid")" || return 1
    if self_related "$pid"; then
        M_REASON="PID $pid is this script or one of its ancestors"
        return 0
    fi
    if [[ ! -O "/proc/$pid" ]]; then
        [[ -e "/proc/$pid" ]] || return 1
        M_REASON="PID $pid belongs to another user"
        return 0
    fi
    # Our own process always lets us read its cwd, unless it is exiting and has
    # already released it: that one is treated as gone.
    links="$(stat -L -c %h "/proc/$pid/cwd" 2>/dev/null)" || return 1
    M_DIR="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || return 1
    if [[ "$links" != 0 ]]; then
        M_REASON="PID $pid works in live folder $M_DIR"
        return 0
    fi
    M_DIR="${M_DIR% (deleted)}"
    if [[ -d "$M_DIR" ]]; then
        M_REASON="PID $pid works in a deleted folder whose path exists again (recreada): $M_DIR"
    elif ! in_scope "$M_DIR"; then
        M_REASON="PID $pid works in a deleted folder outside the scope: $M_DIR"
    else
        read_stat "$pid" || return 1
        M_REASON="$(terminal_leader_reason "$pid")"
        [[ -z "$M_REASON" ]] || M_REASON="PID $pid $M_REASON"
    fi
    return 0
}

scan() {
    local links path pid dir anc root
    while read -r links path; do
        [[ "$links" == 0 ]] || continue
        pid="${path#/proc/}"
        pid="${pid%/cwd}"
        [[ -O "/proc/$pid" ]] || continue
        dir="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || continue
        dir="${dir% (deleted)}"
        in_scope "$dir" || continue
        self_related "$pid" && continue
        read_stat "$pid" || continue
        DIR[$pid]="$dir"
        PARENT[$pid]="$P_PPID"
        ORDER+=("$pid")
    done < <(stat -L -c '%h %n' /proc/[0-9]*/cwd 2>/dev/null)

    # A root has no deleted-cwd ancestor at any depth: a live process between
    # two deleted-cwd ones does not split them into separate trees.
    for pid in "${ORDER[@]}"; do
        root=true
        anc="${PARENT[$pid]}"
        while [[ "$anc" -gt 1 ]]; do
            if [[ -n "${DIR[$anc]+set}" ]]; then root=false; break; fi
            read_stat "$anc" || break
            anc="$P_PPID"
        done
        $root && ROOTS+=("$pid")
    done

    local reason
    local -a members=()
    for root in "${ROOTS[@]}"; do
        [[ -z "${CLAIMED[$root]+set}" ]] || continue
        members=()
        reason=""
        while read -r pid; do
            [[ -z "${CLAIMED[$pid]+set}" ]] || continue
            inspect_member "$pid" || continue
            CLAIMED[$pid]=1
            members+=("$pid")
            [[ -n "$M_DIR" ]] && DIR[$pid]="$M_DIR"
            PARENT[$pid]="$P_PPID"
            CMD[$pid]="$M_CMD"
            START[$pid]="$M_START"
            [[ -z "$reason" ]] && reason="$M_REASON"
        done < <(proc_tree_pids "$root")
        # The root exited while being inspected: nothing left to reap there.
        [[ "${members[0]:-}" == "$root" ]] || continue
        MEMBERS[$root]="${members[*]}"
        KEEP[$root]="$reason"
    done
}

# ==============================================================================
# TERMINATE
# ==============================================================================

SIGNALLED=()

# Same process as listed: alive and with the start time recorded then.
same_process() {
    proc_alive "$1" && [[ "$P_START" == "${START[$1]}" ]]
}

# A listed process this run may still signal: deleted cwd in scope whose path
# was not recreated, not ours, not a leader on a live terminal.
killable() {
    local dir
    dir="$(deleted_cwd "$1")" || return 1
    [[ ! -d "$dir" ]] || return 1
    in_scope "$dir" || return 1
    self_related "$1" && return 1
    read_stat "$1" || return 1
    [[ -z "$(terminal_leader_reason "$1")" ]]
}

# SIGTERM to each process listed in the tree headed by $1, head first. The tree
# is not recomputed: a process born after the listing is never signalled.
terminate_tree() {
    local head="$1" pid
    local -a pids=()
    read -r -a pids <<< "${MEMBERS[$head]}"
    for pid in "${pids[@]}"; do
        if ! proc_alive "$pid"; then
            print_info "PID $pid already exited"
            continue
        fi
        if [[ "$P_START" != "${START[$pid]}" ]]; then
            print_info "Keeping PID $pid — it is now another process (start time changed)"
            continue
        fi
        if ! killable "$pid"; then
            if [[ "$pid" == "$head" ]]; then
                print_info "Keeping the tree of PID $head — its head is no longer a deleted-cwd process in scope"
                return
            fi
            print_info "Keeping PID $pid — no longer a deleted-cwd process in scope"
            continue
        fi
        if kill -TERM "$pid" 2>/dev/null; then
            print_success "SIGTERM → PID $pid · ${CMD[$pid]}"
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

    if $DO_KILL && ! [[ -t 0 && -t 1 ]]; then
        print_error "--kill reads its confirmation from a terminal: run it with stdin and stdout on a tty. Nothing killed."
        exit 1
    fi

    print_header "REAP DELETED-CWD PROCESSES"
    [[ -n "$SCOPE" ]] && print_info "Scope: ${SCOPE}"
    if $DO_KILL; then
        print_warning "Mode: ${BOLD}KILL${NC} — asks before terminating"
    else
        print_info "Mode: list (use --kill to terminate)"
    fi

    print_section "Processes whose working directory was deleted"
    scan

    local -a kept=() heads=() targets=() members=()
    local pid head
    for head in "${ROOTS[@]}"; do
        [[ -n "${MEMBERS[$head]+set}" ]] || continue
        if [[ -n "${KEEP[$head]}" ]]; then kept+=("$head"); else heads+=("$head"); fi
    done

    if [[ ${#kept[@]} -gt 0 ]]; then
        print_info "Skipping ${BOLD}${#kept[@]}${NC} tree(s) in use:"
        for head in "${kept[@]}"; do
            read -r -a members <<< "${MEMBERS[$head]}"
            echo "    • PID $head · PPID ${PARENT[$head]} · ${DIR[$head]} · ${CMD[$head]} · ${KEEP[$head]} (${#members[@]} process(es) kept)"
        done
        echo
    fi

    if [[ ${#heads[@]} -eq 0 ]]; then
        print_success "Processes to reap: none"
        exit 0
    fi

    for head in "${heads[@]}"; do
        read -r -a members <<< "${MEMBERS[$head]}"
        targets+=("${members[@]}")
    done
    local total_mb
    total_mb="$(pids_rss_mb "${targets[@]}")"

    print_warning "Found ${BOLD}${#targets[@]}${NC} process(es) in ${#heads[@]} tree(s), RSS ${BOLD}${total_mb} MB${NC} total:"
    for head in "${heads[@]}"; do
        read -r -a members <<< "${MEMBERS[$head]}"
        print_row "    " "$head"
        for pid in "${members[@]:1}"; do
            print_row "      " "$pid"
        done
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
            same_process "$pid" && survivors+=("$pid")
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
