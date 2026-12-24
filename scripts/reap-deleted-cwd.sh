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
#   - A process is the user's when its real uid (the "Uid:" line of
#     /proc/PID/status, readable even when it is not dumpable) is the user's.
#   - Processes are grouped in trees: a grouped process with no grouped
#     ancestor, plus all its descendants. Grouped are the user's processes in
#     a deleted folder and the unreadable ones that are not dumpable (their
#     /proc/PID is not the user's or their fd table cannot be read): their
#     folder may be deleted, so they head or join a tree and keep it. One
#     unreadable only through capabilities (/proc/PID is the user's and its fd
#     table reads, like systemd --user) is not grouped: as a subreaper it
#     would adopt every orphan and keep them all. Grouping ignores the
#     scope and includes the script's own ancestors, so a protected ancestor
#     never splits its tree. A whole tree is listed as skipped, with its
#     reason, and never signalled when any process in it is this script, one
#     of its ancestors or helpers, leads its process group on a terminal
#     (tty_nr, field 7 of /proc/PID/stat, not 0: ps only names it), listens on
#     a socket, works in a live folder, works in a deleted folder whose path
#     exists again ("recreada") or outside the scope, or belongs to another
#     user. Listening means a unix socket with flags 00010000, a TCP/TCP6
#     socket in state 0A, or a bound UDP/UDP6 socket (state 07, local port
#     not 0), read from the unix, tcp, tcp6, udp and udp6 tables of the
#     member's own /proc/PID/net (its network namespace, each namespace read
#     once) and matched to the "socket:[inode]" links of /proc/PID/fd. The
#     tables are read on each scan and again before each signal.
#   - A tree is shown only when some member, not the script nor one of its
#     ancestors or helpers, works in a deleted folder inside the scope: trees
#     wholly outside the scope or made only of the script's own processes are
#     not listed at all.
#   - A tree member that still exists but whose stat, cwd, command line, fd
#     table or socket tables cannot be read keeps its whole tree (fail
#     closed); one that exited is ignored.
#   - Commands and folders are printed with every control byte (newline,
#     carriage return, ESC...) replaced by "?": one row per process, always.
#   - --kill needs stdin and stdout on a terminal. After the listing it asks
#     one "(y/N)" question per tree to reap, with its root PID, command and
#     RSS; only "y" or "yes" confirms it, while an empty line, any other answer
#     or end of input does not. Anything typed before each question is
#     discarded. Right before signalling a confirmed tree it walks it again,
#     as it is at that moment, and
#     keeps the whole tree if its head is gone or changed, or if any current
#     member has a reason to be kept. Otherwise it sends SIGTERM only to the
#     processes it listed that are still in that tree with the start time seen
#     when listing. Processes born after the listing are never signalled.
#   - With nothing to reap it prints "none" and exits 0. Exits 1 on bad
#     arguments, as root, on --kill without a terminal, or when a signalled
#     process survives SIGTERM.
#
# Usage:
#   reap-deleted-cwd.sh                     # list
#   reap-deleted-cwd.sh --scope /some/dir   # only folders under that prefix
#   reap-deleted-cwd.sh --kill              # terminate, confirming each tree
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
  --kill        Terminate them (asks for each tree on a terminal; default is to list)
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

# Reads /proc/PID/stat into P_STATE, P_PPID, P_PGRP, P_TTY (tty_nr, 0 = none),
# P_FLAGS (field 9) and P_START (start time, field 22). Fails if the process
# is gone.
read_stat() {
    local line
    local -a f=()
    { read -r line < "/proc/$1/stat"; } 2>/dev/null || return 1
    # The command name sits between the first "(" and the last ")" and may hold
    # spaces or parentheses itself; f[0] is field 3.
    read -r -a f <<< "${line##*) }"
    P_STATE="${f[0]:-}" P_PPID="${f[1]:-}" P_PGRP="${f[2]:-}" P_TTY="${f[4]:-}" P_FLAGS="${f[6]:-0}" P_START="${f[19]:-}"
    [[ -n "$P_START" ]]
}

proc_alive() {
    read_stat "$1" && [[ "$P_STATE" != Z ]]
}

# Reads into P_RUID the real uid of PID: first field of the "Uid:" line of
# /proc/PID/status, readable even when the process is not dumpable or runs
# with privileges the script lacks. Fails if the process is gone.
read_ruid() {
    local key rest
    P_RUID=""
    while read -r key P_RUID rest; do
        [[ "$key" == Uid: ]] && return 0
    done 2>/dev/null < "/proc/$1/status"
    P_RUID=""
    return 1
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

# Prints $1 with every control byte (newline, carriage return, ESC...) replaced
# by "?": a command or folder name can neither forge rows nor drive the terminal.
printable() {
    printf '%s\n' "${1//[[:cntrl:]]/?}"
}

in_scope() {
    [[ -z "$SCOPE" || "$1" == "$SCOPE_PREFIX" || "$1" == "$SCOPE_PREFIX"/* ]]
}

# Prints why PID must be kept, or nothing: it leads its process group on a
# terminal. tty_nr not 0 is enough (the kernel clears it when the terminal
# hangs up); ps only names the terminal in the message and cannot lift the
# protection. Expects read_stat to have just run on PID.
terminal_leader_reason() {
    local pid="$1" tty
    [[ "$P_PGRP" == "$pid" && "$P_TTY" != 0 ]] || return 0
    tty="$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')"
    if [[ -n "$tty" && "$tty" != "?" ]]; then
        echo "leads its process group on terminal /dev/$tty"
    else
        echo "leads its process group on a terminal (tty_nr $P_TTY)"
    fi
}

# Inodes of listening sockets (LISTEN) and the network namespaces whose tables
# are already in it (NETNS_READ). gather_listening empties both: each scan and
# each re-evaluation before a signal reads every namespace again, once.
declare -A LISTEN=() NETNS_READ=()
gather_listening() {
    LISTEN=()
    NETNS_READ=()
}

# Adds to LISTEN the listening sockets of the network namespace of PID, read
# from its own /proc/PID/net (a member can live in another namespace than the
# script): unix sockets with flags 00010000 (__SO_ACCEPTCON), TCP/TCP6 sockets
# in state 0A (LISTEN) and bound UDP/UDP6 sockets (state 07 with a local port
# other than 0). Each namespace, named by /proc/PID/ns/net, is read once.
# Fails if the namespace or one of its tables cannot be read.
load_listening() {
    local pid="$1" ns table file inodes inode
    ns="$(readlink "/proc/$pid/ns/net" 2>/dev/null)" || return 1
    [[ -z "${NETNS_READ[$ns]+set}" ]] || return 0
    for table in unix tcp tcp6 udp udp6; do
        file="/proc/$pid/net/$table"
        # tcp6 and udp6 are absent when the kernel has no IPv6.
        [[ "$table" == *6 && ! -e "$file" ]] && continue
        inodes="$(awk -v table="$table" '
            table == "unix" { if ($4 == "00010000") print $7; next }
            table ~ /^tcp/  { if ($4 == "0A") print $10; next }
            $4 == "07" && $2 !~ /:0000$/ { print $10 }' "$file" 2>/dev/null)" || return 1
        for inode in $inodes; do LISTEN[$inode]=1; done
    done
    NETNS_READ[$ns]=1
}

# Prints why PID must be kept for listening on a socket, or nothing. Fails when
# its socket tables or fd table cannot be read, so the caller retries and then
# keeps the tree.
listen_reason() {
    local pid="$1" names fd out link
    local -a fds=() links=()
    load_listening "$pid" || return 1
    # ls reads the directory for real: an fd table that cannot be read fails
    # here instead of looking empty, as an unmatched glob would. An empty one
    # yields no names and no fds.
    names="$(ls -A "/proc/$pid/fd" 2>/dev/null)" || return 1
    for fd in $names; do fds+=("/proc/$pid/fd/$fd"); done
    [[ ${#fds[@]} -gt 0 ]] || return 0
    # One readlink for the whole table. It fails if an fd closed meanwhile;
    # then each fd is read alone, so a closed fd is told from an unreadable one.
    if out="$(readlink -- "${fds[@]}" 2>/dev/null)"; then
        mapfile -t links <<< "$out"
    else
        for fd in "${fds[@]}"; do
            if link="$(readlink -- "$fd" 2>/dev/null)"; then
                links+=("$link")
            elif [[ -L "$fd" ]]; then
                return 1
            fi
        done
    fi
    for link in "${links[@]}"; do
        [[ "$link" =~ ^socket:\[([0-9]+)\]$ ]] || continue
        if [[ -n "${LISTEN[${BASH_REMATCH[1]}]+set}" ]]; then
            echo "PID $pid listens on a socket (inode ${BASH_REMATCH[1]})"
            return 0
        fi
    done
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
declare -A DIR=() PARENT=() CMD=() START=() KEEP=() MEMBERS=() CLAIMED=() SHOWN=()

# Inspects PID as a member of a tree: sets M_DIR, M_CMD, M_PPID and M_START,
# M_REASON when the member keeps its whole tree alive, and M_SHOWS=true when it
# works in a deleted folder inside the scope and is not one of the script's own
# processes (it makes its tree visible). Fails if it is gone or could not be
# read.
inspect_member() {
    local pid="$1" links
    M_DIR="" M_CMD="" M_PPID="" M_START="" M_REASON="" M_SHOWS=false
    proc_alive "$pid" || return 1
    M_START="$P_START" M_PPID="$P_PPID"
    M_CMD="$(proc_cmd "$pid")" || return 1
    if self_related "$pid"; then
        M_REASON="PID $pid is this script or one of its ancestors"
        return 0
    fi
    read_ruid "$pid" || return 1
    if [[ "$P_RUID" != "$UID" ]]; then
        M_REASON="PID $pid belongs to another user"
        return 0
    fi
    # A process of ours hides its cwd when it is not dumpable or holds
    # privileges the script lacks: alive and not exiting (PF_EXITING, 0x4 in
    # the flags), it keeps its tree at once. One exiting may already have
    # released its cwd: the caller retries and ignores it once gone.
    if ! links="$(stat -L -c %h "/proc/$pid/cwd" 2>/dev/null)" ||
       ! M_DIR="$(readlink "/proc/$pid/cwd" 2>/dev/null)"; then
        proc_alive "$pid" && (( (P_FLAGS & 4) == 0 )) || return 1
        M_DIR=""
        M_REASON="PID $pid is yours but its folder is unreadable (not dumpable or privileged): tree kept"
        return 0
    fi
    if [[ "$links" != 0 ]]; then
        M_REASON="PID $pid works in live folder $M_DIR"
        return 0
    fi
    M_DIR="${M_DIR% (deleted)}"
    in_scope "$M_DIR" && M_SHOWS=true
    if [[ -d "$M_DIR" ]]; then
        M_REASON="PID $pid works in a deleted folder whose path exists again (recreada): $M_DIR"
    elif ! in_scope "$M_DIR"; then
        M_REASON="PID $pid works in a deleted folder outside the scope: $M_DIR"
    else
        read_stat "$pid" || return 1
        M_REASON="$(terminal_leader_reason "$pid")"
        [[ -z "$M_REASON" ]] || M_REASON="PID $pid $M_REASON"
    fi
    if [[ -z "$M_REASON" ]]; then
        M_REASON="$(listen_reason "$pid")" || return 1
    fi
    return 0
}

# The process exited: its PID is free or it is a zombie.
pid_gone() {
    if read_stat "$1"; then
        [[ "$P_STATE" == [ZX] ]]
    else
        [[ ! -e "/proc/$1" ]]
    fi
}

# inspect_member, failing closed: fails only when PID exited. A process that
# still exists but stays unreadable gets a reason that keeps its tree.
inspect_tree_member() {
    local pid="$1" try
    for try in 1 2 3 4 5 6 7 8 9 10; do
        inspect_member "$pid" && return 0
        pid_gone "$pid" && return 1
        (( try < 10 )) && sleep 0.01
    done
    M_REASON="PID $pid exists but its /proc entries are unreadable: tree kept"
    return 0
}

scan() {
    local links path pid dir anc root ruid _
    local -a mine=()
    local -A cwd_links=()
    gather_listening
    # Processes of ours by real uid (the "Uid:" line of /proc/PID/status, which
    # stays readable when the process is not dumpable); others stay out.
    while read -r path ruid _; do
        [[ "$ruid" == "$UID" ]] || continue
        pid="${path#/proc/}"
        mine+=("${pid%%/*}")
    done < <(grep -H '^Uid:' /proc/[0-9]*/status 2>/dev/null)
    while read -r links path; do
        pid="${path#/proc/}"
        cwd_links[${pid%/cwd}]="$links"
    done < <(stat -L -c '%h %n' /proc/[0-9]*/cwd 2>/dev/null)
    # Grouped: those in a deleted folder, and the unreadable ones that are not
    # dumpable (/proc/PID not ours, or its fd table unreadable): their folder
    # may be deleted too, so they head or join a tree and keep it.
    for pid in "${mine[@]}"; do
        links="${cwd_links[$pid]:-}"
        if [[ "$links" == 0 ]]; then
            dir="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || continue
            dir="${dir% (deleted)}"
        # One unreadable only through capabilities (systemd --user) stays out:
        # as a subreaper it would adopt every orphan and keep them all.
        elif [[ ! -r "/proc/$pid/fd" || ( -z "$links" && ! -O "/proc/$pid" ) ]]; then
            dir="(unreadable)"
        else
            continue
        fi
        proc_alive "$pid" || continue
        DIR[$pid]="$dir"
        PARENT[$pid]="$P_PPID"
        ORDER+=("$pid")
    done

    # A root has no grouped ancestor at any depth: a live process between two
    # grouped ones does not split them into separate trees.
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

    local reason shown
    local -a members=()
    for root in "${ROOTS[@]}"; do
        [[ -z "${CLAIMED[$root]+set}" ]] || continue
        members=()
        reason=""
        shown=false
        while read -r pid; do
            [[ -z "${CLAIMED[$pid]+set}" ]] || continue
            inspect_tree_member "$pid" || continue
            CLAIMED[$pid]=1
            members+=("$pid")
            [[ -n "$M_DIR" ]] && DIR[$pid]="$M_DIR"
            [[ -n "$M_PPID" ]] && PARENT[$pid]="$M_PPID"
            CMD[$pid]="$M_CMD"
            START[$pid]="$M_START"
            [[ -z "$reason" ]] && reason="$M_REASON"
            $M_SHOWS && shown=true
        done < <(proc_tree_pids "$root")
        # The root exited while being inspected: nothing left to reap there.
        [[ "${members[0]:-}" == "$root" ]] || continue
        MEMBERS[$root]="${members[*]}"
        KEEP[$root]="$reason"
        $shown && SHOWN[$root]=1
    done
}

# ==============================================================================
# TERMINATE
# ==============================================================================

SIGNALLED=()
SIGNALLED_MB=0
RECHECK_REASON=""
declare -A NOW_START=()

# Same process as listed: alive and with the start time recorded then.
same_process() {
    proc_alive "$1" && [[ "$P_START" == "${START[$1]}" ]]
}

# Walks the tree headed by $1 again, as it is now, with the listening sockets
# read again. Sets RECHECK_REASON when the whole tree must be kept: its head is
# gone or is another process, or a current member, listed or not, has a reason
# to be kept. Otherwise fills NOW_START with the start time of every current
# member.
recheck_tree() {
    local head="$1" pid
    RECHECK_REASON=""
    NOW_START=()
    gather_listening
    if ! same_process "$head"; then
        RECHECK_REASON="its head exited or is now another process"
        return
    fi
    while read -r pid; do
        inspect_tree_member "$pid" || continue
        if [[ -n "$M_REASON" ]]; then
            RECHECK_REASON="$M_REASON"
            return
        fi
        NOW_START[$pid]="$M_START"
    done < <(proc_tree_pids "$head")
    [[ "${NOW_START[$head]:-}" == "${START[$head]}" ]] ||
        RECHECK_REASON="its head exited or is now another process"
}

# SIGTERM to each process listed in the tree headed by $1, head first, once
# recheck_tree finds nothing to keep. Only listed processes still in the tree
# with their listed start time are signalled: one born after the listing never.
terminate_tree() {
    local head="$1" pid
    local -a pids=() go=()
    recheck_tree "$head"
    if [[ -n "$RECHECK_REASON" ]]; then
        print_info "Keeping the tree of PID $head — $(printable "$RECHECK_REASON")"
        return
    fi
    read -r -a pids <<< "${MEMBERS[$head]}"
    for pid in "${pids[@]}"; do
        if [[ -z "${NOW_START[$pid]+set}" ]]; then
            print_info "PID $pid already exited or left the tree — not signalled"
        elif [[ "${NOW_START[$pid]}" != "${START[$pid]}" ]]; then
            print_info "Keeping PID $pid — it is now another process (start time changed)"
        else
            go+=("$pid")
        fi
    done
    [[ ${#go[@]} -gt 0 ]] || return
    SIGNALLED_MB=$(( SIGNALLED_MB + $(pids_rss_mb "${go[@]}") ))
    for pid in "${go[@]}"; do
        if kill -TERM "$pid" 2>/dev/null; then
            print_success "SIGTERM → PID $pid · $(printable "${CMD[$pid]}")"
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
    echo "${indent}• PID $pid · PPID ${PARENT[$pid]} · RSS $(pids_rss_mb "$pid") MB · $(printable "${DIR[$pid]}") · $(printable "${CMD[$pid]}")"
}

main() {
    require_command "ps" "ps is required to inspect processes"

    if $DO_KILL && ! [[ -t 0 && -t 1 ]]; then
        print_error "--kill reads its confirmation from a terminal: run it with stdin and stdout on a tty. Nothing killed."
        exit 1
    fi

    print_header "REAP DELETED-CWD PROCESSES"
    [[ -n "$SCOPE" ]] && print_info "Scope: $(printable "$SCOPE")"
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
        [[ -n "${SHOWN[$head]+set}" ]] || continue
        if [[ -n "${KEEP[$head]}" ]]; then kept+=("$head"); else heads+=("$head"); fi
    done

    if [[ ${#kept[@]} -gt 0 ]]; then
        print_info "Skipping ${BOLD}${#kept[@]}${NC} tree(s) in use:"
        for head in "${kept[@]}"; do
            read -r -a members <<< "${MEMBERS[$head]}"
            echo "    • PID $head · PPID ${PARENT[$head]} · $(printable "${DIR[$head]}") · $(printable "${CMD[$head]}") · $(printable "${KEEP[$head]}") (${#members[@]} process(es) kept)"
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
    local answer mb
    local -a confirmed=()
    for head in "${heads[@]}"; do
        read -r -a members <<< "${MEMBERS[$head]}"
        mb="$(pids_rss_mb "${members[@]}")"
        # Only an answer typed after the question counts: drain what is already
        # queued on the terminal first. read -n switches the tty to
        # non-canonical mode, so an unfinished line is drained too (read -t 0
        # alone only sees complete lines); the timeout ends the loop once the
        # queue is empty, and EOF ends it as well. Pure bash: no tcflush helper
        # or extra dependency.
        while read -r -t 0.05 -n 10000 _; do :; done
        printf 'Terminate the tree of PID %s · %s · %s process(es), RSS %s MB? (y/N): ' \
            "$head" "$(printable "${CMD[$head]}")" "${#members[@]}" "$mb"
        # End of input confirms neither this tree nor the ones after it.
        if ! read -r answer; then
            echo
            break
        fi
        [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]] && confirmed+=("$head")
    done
    echo
    if [[ ${#confirmed[@]} -eq 0 ]]; then
        print_info "No tree confirmed. Nothing killed."
        exit 0
    fi

    print_section "Terminating"
    for head in "${confirmed[@]}"; do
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
    print_success "Sent SIGTERM to ${#SIGNALLED[@]} process(es), ~${SIGNALLED_MB} MB."
    if [[ ${#survivors[@]} -gt 0 ]]; then
        print_warning "Still alive after SIGTERM: PID ${survivors[*]} — re-run, or kill -9 them by hand."
        exit 1
    fi
}

main "$@"
