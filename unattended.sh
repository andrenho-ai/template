#!/usr/bin/env bash
# Unattended queue: runs each item of .claude/NEXT.txt in its own interactive Claude session
# (fresh context per item), skips items that need a question answered, and waits out the usage
# limit. Run it inside tmux; each session gets its own tmux window:
#
#   tmux new -s queue ./unattended.sh
#
# Items (one per line, see README.md "Unattended work"):
#   - a task ID (8.10) or IDs joined with '+' (9.2.2+9.2.3), optionally followed by a note
#     ("9.11 keep the old API too"): the session gets the note as the user's instruction;
#   - failures: fix the failures in .claude/FAILURE.md;
#   - an instruction (fix the ping timeout, with or without double quotes);
#   - a command (/test, /handoff, ...), run as-is;
#   - '#' comments and blank lines are ignored; 'stop' ends the run.
# Task IDs, failures and instructions run as `/dev --unattended <item> [note: <text>]`.
#
# The driver takes the first item, and when it ends reads the file again, so the list can be
# edited and reordered while the queue runs. Done items are removed from the file; skipped and
# failed ones stay (and are not retried in this run). Task IDs that are not planned ([p] in
# TASKS.md; for a task with subtasks, its pending subtasks) are skipped without starting Claude;
# tasks already done ([x]) are removed.
#
# Before starting, a short Claude call (resolve_deps below) adds the missing dependencies of the
# listed tasks to NEXT.txt, in order; --no-deps skips that.
# Options: --model <name> overrides the model of every item. Without it, each task runs on the
# model recommended in its plan (### Model in the task file; the strongest one for '+' items and
# tasks with subtasks); failures and instructions on Sonnet; /test on Haiku; other commands on
# Sonnet.
#
# The report is .claude/QUEUE_REPORT.md (started fresh every run; the previous one is moved to
# .claude/logs/), the driver's log .claude/logs/driver.log. Each session has Remote Control on,
# named "queue <n>: <item>", so it shows in the Claude app. Notifications go through
# scripts/notify-slack.sh.
#
# Sessions are interactive (Remote Control needs that; `claude -p` ignores it), so they
# never exit on their own. The driver ends an item when:
#   - the Stop hook fired (end of turn) and the report gained an entry (commands: the Stop hook
#     fired), or the transcript then stayed idle for IDLE_DONE seconds: done;
#   - the transcript's last entry is an API error, idle for ERROR_SETTLE seconds: a usage
#     limit (sleep until the reset, then resume) or another error (retry);
#   - the window closed by itself: an error (retry);
#   - MAX_ITEM_SECONDS passed: failed.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1

# Startup errors: started as `tmux new -s queue ...`, the window would close before the message
# could be read, so wait for Enter there.
die() {
    echo "unattended.sh: $*" >&2
    [ -n "${TMUX:-}" ] && read -rp "Press Enter to close. "
    exit 1
}

MODEL_OVERRIDE= CHECK_DEPS=1
while [ $# -gt 0 ]; do
    case $1 in
    --model) MODEL_OVERRIDE=${2:-}; shift 2 || break ;;
    --no-deps) CHECK_DEPS=0; shift ;;
    *) break ;;
    esac
done
[ $# -eq 0 ] || die "usage: $0 [--model M] [--no-deps]  (items come from .claude/NEXT.txt)"
[ -n "${TMUX:-}" ] || die "run it inside tmux: tmux new -s queue ./unattended.sh"

LOCK=.claude/DEV.lock
NEXT=.claude/NEXT.txt
REPORT=.claude/QUEUE_REPORT.md
TASKS=TASKS.md
LOGS=.claude/logs
TRANSCRIPTS="$HOME/.claude/projects/$(pwd | sed 's/[^a-zA-Z0-9]/-/g')"
LIMIT_FALLBACK_WAIT=1200   # seconds, when the reset time can't be parsed
MAX_ERROR_RETRIES=3        # non-limit errors (network, overload, crash) per item
MAX_ITEM_SECONDS=14400     # 4 hours of wall time per item, limit waits excluded
IDLE_DONE=600              # Stop fired but no report entry: done after this much idle time
ERROR_SETTLE=60            # an API error must stay the last transcript entry this long
POLL=${QUEUE_POLL:-15}

mkdir -p "$LOGS"
log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOGS/driver.log"; }
notify() { scripts/notify-slack.sh "$1" >/dev/null 2>>"$LOGS/driver.log" || log "notify-slack failed: $1"; }

trim() { local s="${1#"${1%%[![:space:]]*}"}"; printf '%s' "${s%"${s##*[![:space:]]}"}"; }

# Lines skipped or failed in this run: they stay in NEXT.txt but are not taken again.
declare -A PASSED=()

# Prints the first item of NEXT.txt (trimmed), ignoring blank lines, '#' comments and items
# already passed over in this run; nothing when there is none.
next_item() {
    [ -e "$NEXT" ] || return 0
    local line t
    while IFS= read -r line || [ -n "$line" ]; do
        t=$(trim "${line%$'\r'}")
        [[ -z "$t" || "$t" == \#* ]] && continue
        [[ -n "${PASSED[$t]:-}" ]] && continue
        printf '%s\n' "$t"; return 0
    done < "$NEXT"
}

# Deletes the first line of NEXT.txt equal to $1 (trimmed). It matches by text, not position,
# because the list may have been reordered while the item ran; a line already gone is fine.
remove_item() {
    python3 - "$NEXT" "$1" <<'PYREMOVE'
import os, sys
path, item = sys.argv[1], sys.argv[2]
try:
    lines = open(path, encoding="utf-8").read().splitlines(keepends=True)
except FileNotFoundError:
    sys.exit()
for i, line in enumerate(lines):
    if line.strip() == item:
        del lines[i]
        open(path + ".tmp", "w", encoding="utf-8").writelines(lines)
        os.replace(path + ".tmp", path)
        break
PYREMOVE
}

# Prints the status marker of a task ID in TASKS.md (e.g. "p", " ", "x", "!"), or nothing.
task_status() {
    local id_re
    id_re=$(sed 's/\./\\./g' <<<"$1")
    grep -oE "^[[:space:]]*- \[.\] ${id_re}( |$)" "$TASKS" 2>/dev/null \
        | head -1 | sed -E 's/^[[:space:]]*- \[(.)\].*/\1/'
}

# Prints the status markers of the subtasks of task $1 that are not done.
pending_subtask_status() {
    local id_re
    id_re=$(sed 's/\./\\./g' <<<"$1")
    grep -oE "^[[:space:]]*- \[[^x]\] ${id_re}\.[0-9.]+( |$)" "$TASKS" 2>/dev/null \
        | sed -E 's/^[[:space:]]*- \[(.)\].*/\1/'
}

# Checks whether task $1 can run unattended. Prints "done", "ok", or the reason it can't.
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

# Prints the strongest model (opus > sonnet > haiku) recommended in the task files of the given
# task IDs and their subtasks (### Model in the plan), or sonnet if none is found.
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

# Prints the status line (DONE ... / SKIPPED: ... / FAILED: ...) of the last report entry for
# item $1 written after line $2 of the report. Quotes are ignored when matching the header.
report_result() {
    tail -n +"$(( $2 + 1 ))" "$REPORT" 2>/dev/null | awk -v item="$1" '
        function bare(s) { gsub(/"/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
        /^## / { found = (bare(substr($0, 4)) == bare(item)); next }
        found && /^(DONE|SKIPPED|FAILED)/ { res = $0; found = 0 }
        END { print res }'
}

[ -n "$(next_item)" ] || die "$NEXT is missing or empty: write the items there, one per line"
# Take the lock first, atomically (noclobber), so two drivers started together can't both run.
if ! ( set -o noclobber; echo "Unattended queue (driver $$), items from $NEXT. Started $(date -Iseconds)" > "$LOCK" ) 2>/dev/null; then
    die "$LOCK exists; it is removed only with the user's OK: $(cat "$LOCK")"
fi
trap 'rm -f "$LOCK"' EXIT
if [ -n "$(git status --porcelain)" ]; then
    die "the working tree is dirty; commit or stash it first:
$(git status --short)"
fi

# Adds the missing dependencies of NEXT.txt's tasks, each before the first item that needs it,
# and moves a listed dependency that comes after its dependent. Dependencies are free text in
# the task files ("after X", "needs X", "depends on X"), so a read-only Claude call reads them;
# the driver writes the list it returns, shows the changes and waits a minute.
resolve_deps() {
    local out list
    echo "Checking the dependencies of $NEXT (a short Claude call)..."
    out=$(claude -p --model sonnet --allowedTools "Read Grep Glob Bash(git log:*)" <<'PROMPT'
You check task dependencies for the unattended queue of this repository. Use only read-only tools.

.claude/NEXT.txt holds the queue, one item per line: a task ID or a "+" group of them (e.g. 9.2.2+9.2.3),
optionally followed by a note (free text after a space); the word "failures"; a free-text instruction (a line
not starting with a task ID); a command starting with "/" (e.g. /test); a comment starting with "#"; or "stop".

Task IDs are numbers separated by dots (3, 3.4, 3.4.5). TASKS.md lists every task as
"- [status] ID Title -> [task](.claude/tasks/ID.md)", with status [ ] new, [p] planned, [x] done, [!] blocked;
its Done section and .claude/archive/TASKS_DONE.md hold done tasks. Each task's file .claude/tasks/<ID>.md
holds its notes and plan (archived ones are in .claude/archive/tasks/).

For each task item, find the tasks it depends on: what its task file and its parent's task file say ("after X",
"needs X", "depends on X", "builds on X", "Order: a -> b"). A task ID with subtasks stands for its subtasks,
in order. Follow dependencies recursively. A dependency counts as done when TASKS.md or the archive marks it
[x], or `git log --oneline --grep '^<ID>:'` finds its commit. Ignore dependencies on things outside the repo.

Make the new list:
- Insert each missing (not done, not in the list) dependency right before the first item that needs it,
  dependencies before dependents, at the finest granularity TASKS.md uses (e.g. 9.2.1, not 9.2).
- Move a listed item that comes after an item depending on it to right before that item.
- Change nothing else: keep every other line, its order, and its note exactly as written, including
  comments, "stop", "failures", commands and free-text instructions.

Answer with the complete new list between a line "BEGIN LIST" and a line "END LIST", one item per line,
then one line per change: "+ <task>  (needed by <item>)" or "moved <task> before <item>". If nothing
changes, give the list unchanged and the line "no changes".
PROMPT
    ) || die "the dependency check failed (claude exited with an error); fix it, or start with --no-deps"
    list=$(printf '%s\n' "$out" | awk '/^END LIST$/ { f = 0 } f; /^BEGIN LIST$/ { f = 1 }')
    [ -n "$list" ] || die "the dependency check gave no list; its answer:
$out
Start with --no-deps to skip the check."
    printf '%s\n' "$list" > "$NEXT.tmp" && mv "$NEXT.tmp" "$NEXT"
    printf '%s\n' "$out" | awk '/^END LIST$/ { f = 1; next } f && NF' | while IFS= read -r c; do log "dependency check: $c"; done
    echo "Queue: $(awk 'NF && !/^#/' "$NEXT" | paste -sd ' ')"
    read -rt 60 -p "Starting in 60 s (Enter: now, Ctrl-c: abort and edit $NEXT, then start with --no-deps). " || echo
}

[ "$CHECK_DEPS" = 1 ] && resolve_deps
[ -n "$(next_item)" ] || die "$NEXT is empty after the dependency check"

[ -s "$REPORT" ] && mv "$REPORT" "$LOGS/queue-report-$(date +%Y%m%d-%H%M%S).md"
printf '# Queue report %s\n\nItems at start (from %s): %s\n\n' "$(date '+%F %T')" "$NEXT" \
    "$(awk 'NF && !/^#/' "$NEXT" | paste -sd ' ')" > "$REPORT"

# The Stop hook copies its input to $QUEUE_MARKER; only queue sessions set that variable.
HOOK_CMD='[ -n "$QUEUE_MARKER" ] && cat > "$QUEUE_MARKER.tmp" && mv "$QUEUE_MARKER.tmp" "$QUEUE_MARKER"; exit 0'
SETTINGS=$(python3 -c 'import json,sys; print(json.dumps({"hooks": {"Stop": [{"hooks": [{"type": "command", "command": sys.argv[1]}]}]}}))' "$HOOK_CMD")

# Reads a transcript's tail; prints "limit <wait_seconds>", "error 0" or "none 0".
# An API error counts only while it is the last entry and the file has been idle ERROR_SETTLE seconds.
api_error() {
    python3 - "$1" "$LIMIT_FALLBACK_WAIT" "$ERROR_SETTLE" <<'EOF'
import json, os, re, subprocess, sys, time
path, fallback, settle = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
try:
    if time.time() - os.path.getmtime(path) < settle: raise OSError
    lines = open(path).read().splitlines()[-30:]
except OSError:
    print("none 0"); sys.exit()
last = None
for line in lines:
    try: d = json.loads(line)
    except ValueError: continue
    if d.get("type") in ("user", "assistant"): last = d
if not last or not last.get("isApiErrorMessage"):
    print("none 0"); sys.exit()
text = " ".join(c.get("text", "") for c in last.get("message", {}).get("content", []) if isinstance(c, dict))
if last.get("error") != "rate_limit" and "limit" not in text.lower():
    print("error 0"); sys.exit()
wait = fallback
m = re.search(r"resets\s+(?:at\s+)?([^(·]+?)\s*(?:\(|·|$)", text)   # "resets 6:20pm (...)", "resets Dec 11, 6am (...)"
if m:
    out = subprocess.run(["date", "-d", m.group(1).replace(",", ""), "+%s"], capture_output=True, text=True)
    if out.returncode == 0:
        wait = int(out.stdout) - int(time.time())
        if wait < 0: wait += 86400
print("limit", max(wait, 0) + 120)                                 # 2-minute margin
EOF
}

window_alive() { tmux list-windows -a -F '#{window_id}' 2>/dev/null | grep -qx "$1"; }

# Runs one session (new, or resumed when $2 is "resume") in its own tmux window and waits
# for it to end. $3 is the prompt (or the label, when resuming), $5 is "command" for commands.
# Sets OUTCOME (done | limit | error | timeout) and WAIT.
run_session() {
    local n=$1 mode=$2 prompt=$3 sid=$4 kind=$5 marker="$LOGS/$n.stop"
    local transcript="$TRANSCRIPTS/$sid.jsonl" reports_before args wid
    reports_before=$(grep -c '^## ' "$REPORT")
    rm -f "$marker"
    args=(--remote-control "queue $n: $prompt" --permission-mode auto --settings "$SETTINGS" --model "$MODEL")
    if [ "$mode" = resume ]; then
        args+=(--resume "$sid" "The session was interrupted (usage limit or error). Continue the item where you stopped.")
    else
        args+=(--session-id "$sid" "$prompt")
    fi
    wid=$(tmux new-window -P -F '#{window_id}' -n "q$n" -c "$PWD" -e "QUEUE_MARKER=$PWD/$marker" \
        bash -c 'claude "$@" 2>>"$0"' "$PWD/$LOGS/driver.log" "${args[@]}")
    local start=$SECONDS stop_seen=0 err
    OUTCOME=error WAIT=0
    while :; do
        sleep "$POLL"
        read -r err WAIT < <(api_error "$transcript")
        if [ "$err" = limit ]; then OUTCOME=limit; break; fi
        if [ "$err" = error ]; then OUTCOME=error; break; fi
        if [ -e "$marker" ]; then
            stop_seen=1
            if [ "$kind" = command ] || [ "$(grep -c '^## ' "$REPORT")" -gt "$reports_before" ]; then OUTCOME=done; break; fi
        fi
        if [ "$stop_seen" = 1 ] && [ -e "$transcript" ] &&
           [ $(( $(date +%s) - $(stat -c %Y "$transcript") )) -ge "$IDLE_DONE" ]; then
            log "item $n: ended without a report entry"; OUTCOME=done; break
        fi
        if ! window_alive "$wid"; then log "item $n: the session's window closed by itself"; OUTCOME=error; break; fi
        if [ $(( SECONDS - start )) -ge "$MAX_ITEM_SECONDS" ]; then OUTCOME=timeout; break; fi
    done
    window_alive "$wid" && tmux kill-window -t "$wid"
}

# Skips line $1 for this run (it stays in NEXT.txt), recording reason $2 in the report.
pass_over() {
    PASSED[$1]=1
    printf '## %s\n\nSKIPPED: %s (by the driver)\n\n' "$2" "$3" >> "$REPORT"
    log "skipped: $1 ($3)"
    notify "*Skipped* $2: $3"
}

n=0
TASK_RE='^([0-9]+(\.[0-9]+)*(\+[0-9]+(\.[0-9]+)*)*)([[:space:]]+(.*))?$'
while line=$(next_item) && [ -n "$line" ]; do
    if [ "$line" = stop ]; then log "reached 'stop'"; break; fi
    n=$((n + 1))
    item=$line note= kind=dev
    if [[ $line == /* ]]; then
        kind=command
        case "$line" in /test*) MODEL=haiku ;; *) MODEL=sonnet ;; esac
        prompt=$line
    elif [[ $line =~ $TASK_RE ]]; then
        item=${BASH_REMATCH[1]} note=${BASH_REMATCH[6]}
        IFS='+' read -ra ids <<<"$item"
        reason= all_done=1
        for id in "${ids[@]}"; do
            r=$(check_task "$id")
            [ "$r" = done ] && continue
            all_done=0
            [ "$r" != ok ] && { reason=$r; break; }
        done
        if [ "$all_done" = 1 ]; then remove_item "$line"; log "already done, removed: $line"; continue; fi
        if [ -n "$reason" ]; then pass_over "$line" "$item" "$reason"; continue; fi
        MODEL=$(task_model "${ids[@]}")
        prompt="/dev --unattended $item${note:+ note: $note}"
    elif [ "$line" = failures ] || [[ $line == \"*\" ]]; then
        MODEL=sonnet prompt="/dev --unattended $line"
    else
        item="\"$line\"" MODEL=sonnet prompt="/dev --unattended \"$line\""
    fi
    [ -n "$MODEL_OVERRIDE" ] && MODEL=$MODEL_OVERRIDE

    sid=$(python3 -c 'import uuid; print(uuid.uuid4())')
    log "item $n: $line (model $MODEL, session $sid)"
    head_before=$(git rev-parse HEAD)
    report_before=$(wc -l < "$REPORT")
    mode=new errors=0
    while :; do
        run_session "$n" "$mode" "$prompt" "$sid" "$kind"
        case "$OUTCOME" in
        done) break ;;
        timeout)
            log "item $n: no end after ${MAX_ITEM_SECONDS}s; giving up"
            printf '## %s\n\nFAILED: still running after %s s; see the transcript of session %s.\n\n' \
                "$item" "$MAX_ITEM_SECONDS" "$sid" >> "$REPORT"
            break ;;
        limit)
            log "usage limit; sleeping ${WAIT}s (until $(date -d "+${WAIT} sec" '+%H:%M'))"
            sleep "$WAIT" ;;
        error)
            errors=$((errors + 1))
            if [ "$errors" -gt "$MAX_ERROR_RETRIES" ]; then
                log "item $n: giving up after $MAX_ERROR_RETRIES errors"
                printf '## %s\n\nFAILED: the session kept erroring; see the transcript of session %s and driver.log.\n\n' \
                    "$item" "$sid" >> "$REPORT"
                break
            fi
            log "session error ($errors/$MAX_ERROR_RETRIES); retrying in 5 min"
            sleep 300 ;;
        esac
        # Resume when the session got far enough to save a transcript; else start over.
        if [ -e "$TRANSCRIPTS/$sid.jsonl" ]; then mode=resume; else mode=new; fi
    done
    # A session that died mid-work may leave changes behind: park them so the next item starts clean.
    if [ -n "$(git status --porcelain)" ]; then
        git stash push -u -m "queue: leftover of $item" >/dev/null
        log "item $n: stashed leftover changes"
        printf 'Leftover changes of %s stashed as "queue: leftover of %s".\n\n' "$item" "$item" >> "$REPORT"
    fi
    [ "$(git rev-parse HEAD)" != "$head_before" ] && log "item $n: committed $(git log --oneline "$head_before"..HEAD | tr '\n' ' ')"

    if [ "$kind" = command ]; then
        remove_item "$line"
        continue
    fi
    result=$(report_result "$item" "$report_before")
    case "$result" in
    DONE*) remove_item "$line"; log "item $n: $result" ;;
    SKIPPED*) PASSED[$line]=1; log "item $n: $result" ;;   # /dev already notified
    *)  PASSED[$line]=1
        log "item $n: ${result:-no report entry}"
        notify "*Failed* $item: ${result:-the session ended without a report entry}" ;;
    esac
done

log "queue finished"
done_n=$(grep -c '^DONE' "$REPORT"); skip_n=$(grep -c '^SKIPPED' "$REPORT"); fail_n=$(grep -c '^FAILED' "$REPORT")
notify "*Queue finished*: $done_n done, $skip_n skipped, $fail_n failed. Report: .claude/QUEUE_REPORT.md"
