#!/usr/bin/env bash

# ==============================================================================
# DOTFILES · LIST DELETED-CWD PROCESSES
# ==============================================================================
# Lists the processes whose working directory was deleted: language and dev
# servers left running after their folder (e.g. a worktree) was removed. It only
# reads /proc and prints; it never acts on a process.
#
# Contract:
#   - Linux only (reads /proc). Elsewhere it prints one info line and exits 0.
#   - Only processes whose real uid (the "Uid:" line of /proc/PID/status) is
#     the user's. A folder is deleted when its link count is 0, never by the
#     " (deleted)" text: a live folder can carry it.
#   - The script, its ancestors and its own helpers are not listed.
#   - One row per process with PID, PPID, RSS, terminal ("-" when none),
#     folder and command. Every control byte (newline, carriage return,
#     ESC...) of a folder or command prints as "?", so a row never splits.
#   - A process that exits during the scan is skipped.
#   - Prints "none" when there is nothing to list. Exits 1 on bad arguments.
#
# Usage:
#   list-deleted-cwd.sh                     # list
#   list-deleted-cwd.sh --scope /some/dir   # only folders under that prefix
# ==============================================================================

set -euo pipefail

# Source shared library (portable: resolves symlinks so it works via Stow)
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

# Any process can exit between two reads of /proc. Each read is checked where it
# happens; errexit would abort the whole scan on the first vanished process.
set +e

SCOPE=""          # folder prefix as given (empty = everywhere)
SCOPE_PREFIX=""   # same prefix without trailing slashes

usage() {
    cat <<'USAGE'
list-deleted-cwd.sh — list processes whose working directory was deleted

  --scope DIR   Only processes whose deleted folder was under DIR
  --help        Show this help
USAGE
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
        --help|-h) usage; exit 0 ;;
        *) print_error "Unknown argument: $1"; usage; exit 1 ;;
    esac
done

if ! is_linux; then
    print_info "Deleted-cwd detection needs Linux /proc; skipped on ${OS}."
    exit 0
fi

# Reads /proc/PID/stat into P_PPID and P_TTY (tty_nr, 0 = none). Fails if the
# process is gone or is a zombie.
read_stat() {
    local line
    local -a f=()
    { line="$(< "/proc/$1/stat")"; } 2>/dev/null || return 1
    # The command name sits between the first "(" and the last ")" and may hold
    # spaces, parentheses or newlines itself; f[0] is field 3.
    read -r -a f <<< "${line##*) }"
    P_PPID="${f[1]:-}" P_TTY="${f[4]:-}"
    [[ -n "$P_TTY" && "${f[0]}" != Z ]]
}

# Reads from /proc/PID/status the real uid into P_RUID and the RSS in kB into
# P_RSS_KB. Fails if the process is gone.
read_status() {
    local key val rest
    P_RUID="" P_RSS_KB=0
    while read -r key val rest; do
        case "$key" in
            Uid:) P_RUID="$val" ;;
            VmRSS:) P_RSS_KB="$val" ;;
        esac
    done 2>/dev/null < "/proc/$1/status"
    [[ -n "$P_RUID" ]]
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

# Prints $1 with every control byte replaced by "?".
printable() {
    printf '%s\n' "${1//[[:cntrl:]]/?}"
}

in_scope() {
    [[ -z "$SCOPE" || "$1" == "$SCOPE_PREFIX" || "$1" == "$SCOPE_PREFIX"/* ]]
}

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

main() {
    local links path pid dir cmd tty total_kb=0
    local -a rows=()

    print_header "LIST DELETED-CWD PROCESSES"
    [[ -n "$SCOPE" ]] && print_info "Scope: $(printable "$SCOPE")"

    # Link count of every readable cwd; a folder with 0 links was deleted.
    while read -r links path; do
        [[ "$links" == 0 ]] || continue
        pid="${path#/proc/}"
        pid="${pid%/cwd}"
        self_related "$pid" && continue
        dir="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || continue
        dir="${dir% (deleted)}"
        in_scope "$dir" || continue
        read_status "$pid" && [[ "$P_RUID" == "$UID" ]] || continue
        read_stat "$pid" || continue
        cmd="$(proc_cmd "$pid")" || continue
        tty="-"
        if [[ "$P_TTY" != 0 ]]; then
            tty="$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')"
            [[ -n "$tty" ]] || tty="?"
        fi
        total_kb=$(( total_kb + P_RSS_KB ))
        rows+=("    • PID $pid  PPID $P_PPID  RSS $(( (P_RSS_KB + 512) / 1024 )) MB  TTY $tty  CWD $(printable "$dir")  CMD $(printable "$cmd")")
    done < <(stat -L -c '%h %n' /proc/[0-9]*/cwd 2>/dev/null)

    if [[ ${#rows[@]} -eq 0 ]]; then
        print_success "Processes with a deleted working directory: none"
        exit 0
    fi

    echo -e "${YELLOW}⚠${NC} Found ${BOLD}${#rows[@]}${NC} process(es), RSS ${BOLD}$(( (total_kb + 512) / 1024 )) MB${NC} total:"
    printf '%s\n' "${rows[@]}"
}

main "$@"
