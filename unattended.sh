#!/usr/bin/env bash
#
# Unattended driver: runs the items queued in .claude/NEXT.txt, one at a time,
# each in a fresh Claude session. See "Unattended work" in README.md and the
# Unattended section of .claude/skills/dev/SKILL.md.
#
#   - One item per line: a task ID (e.g. 8.10), IDs joined with '+'
#     (e.g. 9.2.2+9.2.3), 'failures', an instruction (e.g. fix the ping
#     timeout, with or without quotes), or a command (e.g. /test, /handoff).
#   - Lines starting with '#' and blank lines are ignored.
#   - A line with 'stop' ends the run.
#   - Task IDs, 'failures' and instructions run as `/dev --unattended <item>`. Claude
#     appends an entry to .claude/QUEUE_REPORT.md: `## <item>` followed by
#     `DONE <hash>` or `SKIPPED: <reason>`.
#   - DONE items are removed from the queue. Skipped items stay in the queue
#     and the run continues. Task IDs not planned ([p] in TASKS.md; for a task
#     with subtasks, its pending subtasks) are skipped without starting Claude;
#     tasks already done ([x]) are removed. A missing report counts as skipped.
#   - .claude/QUEUE_REPORT.md is started fresh on every run; the previous one
#     is moved to .claude/logs/.
#   - Commands run as-is; they are removed from the queue if they exit 0.
#   - The file is re-read before every item, so it can be edited during a run.
#   - The driver holds .claude/DEV.lock for the whole run.
#   - Model: for tasks, the one recommended in the plan (### Model in the task
#     file; the strongest one for '+' items and tasks with subtasks); Sonnet
#     for 'failures' and instructions; Haiku for /test; Sonnet for other
#     commands.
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

# Prints the strongest model (opus > sonnet > haiku) recommended in the task
# files of the given task IDs and their subtasks, or sonnet if none is found.
task_model() {
    local id f m best=0
    for id in "$@"; do
        for f in ".claude/tasks/$id.md" .claude/tasks/"$id".*.md; do
            [[ -f "$f" ]] || continue
            m=$(awk '/^### Model/ { getline; print tolower($1); exit }' "$f")
            case "$m" in
                opus*)   (( best < 3 )) && best=3 ;;
                sonnet*) (( best < 2 )) && best=2 ;;
                haiku*)  (( best < 1 )) && best=1 ;;
            esac
        done
    done
    case $best in 3) echo opus ;; 1) echo haiku ;; *) echo sonnet ;; esac
}

# Prints the status markers of the subtasks of task $1 that are not done.
pending_subtask_status() {
    local id_re
    id_re=$(sed 's/\./\\./g' <<<"$1")
    grep -oE "^[[:space:]]*- \[[^x]\] ${id_re}\.[0-9.]+( |$)" "$TASKS" 2>/dev/null \
        | sed -E 's/^[[:space:]]*- \[(.)\].*/\1/'
}

# Checks whether task $1 can run unattended. Prints "done", "ok", or the
# reason it can't.
check_task() {
    local st sub
    st=$(task_status "$1")
    [[ -z "$st" ]] && { echo "$1 not found in $TASKS"; return; }
    [[ "$st" == "x" ]] && { echo "done"; return; }
    sub=$(pending_subtask_status "$1")
    if [[ -n "$sub" ]]; then
        if grep -qv '^p$' <<<"$sub"; then echo "$1 has subtasks that are not planned (run /analyze)"
        else echo "ok"; fi
        return
    fi
    [[ "$st" == "p" ]] && echo "ok" || echo "$1 is [$st], not planned (run /analyze $1)"
}

# Prints the status line (DONE ... / SKIPPED: ...) of the last report entry
# for item $1 written after line $2 of the report. Quotes are ignored when
# matching the entry's header.
report_result() {
    tail -n +"$(( $2 + 1 ))" "$REPORT" 2>/dev/null | awk -v item="$1" '
        function bare(s) { gsub(/"/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
        /^## / { found = (bare(substr($0, 4)) == bare(item)); next }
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

if [[ -s "$REPORT" ]]; then
    mv "$REPORT" "$LOG_DIR/queue-report-$(date +%Y%m%d-%H%M%S).md"
fi
: > "$REPORT"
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
        case "$t" in /test*) model=haiku ;; *) model=sonnet ;; esac
        log "Running: $t (model: $model)"
        # shellcheck disable=SC2086
        if claude -p "$t" --model "$model" $CLAUDE_FLAGS 2>&1 | tee -a "$LOG"; [[ ${PIPESTATUS[0]} -eq 0 ]]; then
            remove_from_queue "$item"; n_done=$((n_done + 1))
            log "Done: $t"
        else
            notify "*Skipped* $t: command failed"
            skipped[$item]=1; n_skipped=$((n_skipped + 1))
        fi
        continue
    fi

    # Task IDs (possibly joined with '+') must be planned; done ones are ignored.
    if [[ "$t" =~ ^[0-9]+(\.[0-9]+)*(\+[0-9]+(\.[0-9]+)*)*$ ]]; then
        reason=""
        all_done=1
        IFS='+' read -ra ids <<<"$t"
        for id in "${ids[@]}"; do
            r=$(check_task "$id")
            [[ "$r" == "done" ]] && continue
            all_done=0
            [[ "$r" != "ok" ]] && { reason="$r"; break; }
        done
        if [[ $all_done -eq 1 ]]; then
            remove_from_queue "$item"
            log "Already done, removed from the queue: $t"
            continue
        fi
        if [[ -n "$reason" ]]; then
            notify "*Skipped* $t: $reason"
            skipped[$item]=1; n_skipped=$((n_skipped + 1))
            continue
        fi
        arg="$t"
        model=$(task_model "${ids[@]}")
    elif [[ "$t" == "failures" || "$t" == \"*\" ]]; then
        arg="$t"; model=sonnet
    else
        arg="\"$t\""; model=sonnet    # instruction without quotes
    fi

    prompt="/dev --unattended $arg"
    start_line=$(wc -l < "$REPORT")
    log "Running: $prompt (model: $model)"
    # shellcheck disable=SC2086
    claude -p "$prompt" --model "$model" $CLAUDE_FLAGS 2>&1 | tee -a "$LOG"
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

log "Unattended run finished: $n_done done, $n_skipped skipped. See $REPORT."
