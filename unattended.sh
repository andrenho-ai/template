#!/usr/bin/env bash
#
# Unattended driver: runs the items queued in .claude/NEXT.txt, one at a time,
# each in a fresh Claude session. See "Unattended work" in README.md and the
# Unattended section of .claude/skills/dev/SKILL.md.
#
#   - One item per line: a task ID (e.g. 8.10, 12.3b1), IDs joined with '+'
#     (e.g. 9.2.2+9.2.3), an instruction (e.g. "fix the ping timeout"), or a
#     command (e.g. /test, /handoff).
#   - Lines starting with '#' and blank lines are ignored.
#   - A line with 'stop' ends the run.
#   - Task IDs and instructions run as `/dev --unattended <item>`. Claude
#     appends an entry to .claude/QUEUE_REPORT.md: `## <item>` followed by
#     `DONE <hash>` or `SKIPPED: <reason>`.
#   - DONE items are removed from the queue. Skipped items stay in the queue
#     and the run continues. Task IDs not planned ([p] in TASKS.md) are
#     skipped without starting Claude. A missing report counts as skipped.
#   - Commands run as-is; they are removed from the queue if they exit 0.
#   - The file is re-read before every item, so it can be edited during a run.
#   - The driver holds .claude/DEV.lock for the whole run.
#
# Environment:
#   CLAUDE_FLAGS  extra flags for claude (default: --permission-mode auto)

set -uo pipefail

cd "$(dirname "$0")"

QUEUE=".claude/NEXT.txt"
TASKS="TASKS.md"
REPORT=".claude/QUEUE_REPORT.md"
LOCK=".claude/DEV.lock"
LOG_DIR=".claude/logs"
CLAUDE_FLAGS="${CLAUDE_FLAGS:---permission-mode auto}"

mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/unattended-$(date +%Y%m%d-%H%M%S).log"

log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }

notify() {
    log "NOTIFY: $*"
    if [[ -x scripts/notify-slack.sh ]]; then
        scripts/notify-slack.sh "$*" >/dev/null 2>&1 || log "notify-slack.sh failed"
    fi
}

trim() { local s="${1#"${1%%[![:space:]]*}"}"; echo "${s%"${s##*[![:space:]]}"}"; }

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

# Prints the status line (DONE ... / SKIPPED: ...) of the last report entry
# for item $1 written after line $2 of the report.
report_result() {
    tail -n +"$(( $2 + 1 ))" "$REPORT" 2>/dev/null | awk -v hdr="## $1" '
        $0 == hdr { found = 1; next }
        found && /^(DONE|SKIPPED)/ { res = $0; found = 0 }
        END { print res }'
}

if [[ ! -f "$QUEUE" ]]; then
    echo "No queue file: $QUEUE"
    exit 0
fi

if [[ -e "$LOCK" ]]; then
    echo "$LOCK exists (held by: $(cat "$LOCK")). It is removed only with the user's OK."
    exit 1
fi
echo "unattended.sh, pid $$, started $(date '+%F %T')" > "$LOCK"
trap 'rm -f "$LOCK"' EXIT

touch "$REPORT"
declare -A skipped=()
n_done=0
n_skipped=0

log "Starting unattended run (log: $LOG)"

while true; do
    item=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        t=$(trim "$line")
        [[ -z "$t" || "$t" == \#* ]] && continue
        [[ -n "${skipped[$line]:-}" ]] && continue
        item="$line"
        break
    done < "$QUEUE"

    [[ -z "$item" ]] && { log "Queue is empty."; break; }

    t=$(trim "$item")
    [[ "$t" == "stop" ]] && { log "Reached 'stop'."; break; }

    # Commands (/test, /handoff, ...) run as-is.
    if [[ "$t" == /* ]]; then
        log "Running: $t"
        # shellcheck disable=SC2086
        if claude -p "$t" $CLAUDE_FLAGS 2>&1 | tee -a "$LOG"; [[ ${PIPESTATUS[0]} -eq 0 ]]; then
            remove_from_queue "$item"; n_done=$((n_done + 1))
            log "Done: $t"
        else
            notify "*Skipped* $t: command failed"
            skipped[$item]=1; n_skipped=$((n_skipped + 1))
        fi
        continue
    fi

    # Task IDs (possibly joined with '+') must be planned.
    if [[ "$t" =~ ^[0-9][0-9a-z.]*(\+[0-9][0-9a-z.]*)*$ ]]; then
        reason=""
        IFS='+' read -ra ids <<<"$t"
        for id in "${ids[@]}"; do
            st=$(task_status "$id")
            if [[ -z "$st" ]]; then reason="$id not found in $TASKS"; break; fi
            if [[ "$st" != "p" ]]; then reason="$id is [$st], not planned (run /analyze $id)"; break; fi
        done
        if [[ -n "$reason" ]]; then
            notify "*Skipped* $t: $reason"
            skipped[$item]=1; n_skipped=$((n_skipped + 1))
            continue
        fi
    fi

    prompt="/dev --unattended $t"
    start_line=$(wc -l < "$REPORT")
    log "Running: $prompt"
    # shellcheck disable=SC2086
    claude -p "$prompt" $CLAUDE_FLAGS 2>&1 | tee -a "$LOG"
    result=$(report_result "$t" "$start_line")

    if [[ "$result" == DONE* ]]; then
        remove_from_queue "$item"; n_done=$((n_done + 1))
        log "Done: $t ($result)"
    else
        # Claude already notified for skips it reported; notify only if it did not report.
        [[ -z "$result" ]] && notify "*Skipped* $t: no entry in $REPORT"
        log "Skipped: $t (${result:-no report})"
        skipped[$item]=1; n_skipped=$((n_skipped + 1))
    fi
done

notify "Unattended run finished: $n_done done, $n_skipped skipped. See $REPORT."
