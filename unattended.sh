#!/usr/bin/env bash
#
# Runs the items queued in .claude/NEXT.txt, one at a time, each in a fresh
# Claude context. See "Unattended work" in README.md.
#
#   - One item per line: a task ID (e.g. 3.4.5), a command (e.g. /test), or a
#     free-text task description.
#   - Lines starting with '#' and blank lines are ignored.
#   - A line with 'stop' ends the run.
#   - A concluded item is removed from the file.
#   - A task ID that is not planned ([p] in TASKS.md) is skipped (left in the
#     file) and the user is notified.
#   - If an item fails, it is left in the file, the user is notified, and the
#     run stops.
#   - The file is re-read before every item, so it can be edited during a run.
#
# Environment:
#   CLAUDE_FLAGS  extra flags for claude (default: --permission-mode auto)

set -uo pipefail

cd "$(dirname "$0")"

QUEUE=".claude/NEXT.txt"
TASKS="TASKS.md"
LOG_DIR=".claude/logs"
CLAUDE_FLAGS="${CLAUDE_FLAGS:---permission-mode auto}"

mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/unattended-$(date +%Y%m%d-%H%M%S).log"

log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }

# TODO: notification mechanism (to be defined).
notify() {
    log "NOTIFY: $*"
}

# Prints the status marker of a task ID in TASKS.md (e.g. "p", " ", "x", "!"),
# or nothing if the task is not found.
task_status() {
    local id_re
    id_re=$(sed 's/\./\\./g' <<<"$1")
    grep -oE "^[[:space:]]*- \[.\] ${id_re}( |$)" "$TASKS" 2>/dev/null \
        | head -1 | sed -E 's/^[[:space:]]*- \[(.)\].*/\1/'
}

# Removes the first line exactly equal to $1 from the queue.
remove_from_queue() {
    local tmp
    tmp=$(mktemp)
    awk -v item="$1" '!done && $0 == item { done = 1; next } { print }' "$QUEUE" > "$tmp" \
        && cat "$tmp" > "$QUEUE"
    rm -f "$tmp"
}

if [[ ! -f "$QUEUE" ]]; then
    echo "No queue file: $QUEUE"
    exit 0
fi

declare -A skipped=()

log "Starting unattended run (log: $LOG)"

while true; do
    # Re-read the queue and pick the first item that is not a comment and
    # was not skipped in this run.
    item=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        trimmed="${line#"${line%%[![:space:]]*}"}"
        trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
        [[ -z "$trimmed" || "$trimmed" == \#* ]] && continue
        [[ -n "${skipped[$line]:-}" ]] && continue
        item="$line"
        break
    done < "$QUEUE"

    if [[ -z "$item" ]]; then
        log "Queue is empty. Done."
        break
    fi

    trimmed="${item#"${item%%[![:space:]]*}"}"
    trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"

    if [[ "$trimmed" == "stop" ]]; then
        log "Reached 'stop'. Done."
        break
    fi

    if [[ "$trimmed" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
        status=$(task_status "$trimmed")
        if [[ "$status" != "p" ]]; then
            if [[ -z "$status" ]]; then
                notify "Task $trimmed not found in $TASKS. Skipped."
            else
                notify "Task $trimmed is [$status], not planned. Skipped; run /analyze $trimmed."
            fi
            skipped[$item]=1
            continue
        fi
        prompt="/dev $trimmed"
    elif [[ "$trimmed" == /* ]]; then
        prompt="$trimmed"
    else
        prompt="/dev $trimmed"
    fi

    log "Running: $prompt"
    # shellcheck disable=SC2086
    if claude -p "$prompt" $CLAUDE_FLAGS 2>&1 | tee -a "$LOG"; then
        remove_from_queue "$item"
        log "Concluded: $prompt"
    else
        notify "Failed: $prompt. Left in the queue; stopping."
        exit 1
    fi
done
