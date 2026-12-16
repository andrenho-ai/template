---
name: dev
description: Implement one or more planned tasks (or fix failures from .claude/FAILURE.md), run related tests, update doc/, mark the tasks done and commit each to master.
argument-hint: "[task IDs... | failures | description]"
disable-model-invocation: true
---

# /dev - implement tasks

Arguments: $ARGUMENTS

If $ARGUMENTS starts with --unattended, follow the Unattended section below. If $ARGUMENTS is empty, make this session a DEVELOP session: changing code, programs, tests and build files. Follow this section (and the queue rules below, when I give items) for the rest of the session and never act outside it. Never parallel. (The master .claude/WORKING_AGREEMENT.md is already loaded by CLAUDE.md.)

## 0. Decide what to work on

- **Task IDs** (e.g. `3.1 3.2.1`): work on each, in the given order. An ID of a task with subtasks means its pending subtasks, in order.
- **`failures`**: fix the failures in `.claude/FAILURE.md` (written by `/test`).
- **A description** that is not an ID: find the matching task in `TASKS.md`. If none matches, treat it as a small ad-hoc change, and say so in the commit message.
- **No arguments:** a DEVELOP session (see above). Propose the next planned (`[p]`) task from `TASKS.md` and ask for confirmation.
- **`+`-joined IDs** and **quoted instructions**: see Arguments at the end.

Failing tests come first: if `.claude/FAILURE.md` lists failures, propose fixing them before starting new work.

Development is never parallel. In an interactive session, take `.claude/DEV.lock` before changing code (write the date and the task in it) and delete it at the end of the session. If it is held by someone else, stop and tell me: it is removed only with my OK. (In unattended mode the lock belongs to the driver; see below.)

For each task, before starting:

- If it is `[x]` (done), skip it and say so.
- If it is `[!]` (blocked), do not implement it: show why it is blocked. Unattended: skip it.
- If it is `[ ]` (not planned): when interactive, ask whether to run `/analyze` first or go ahead anyway. Unattended: skip it.

## 1. Load context

Read the task file (`.claude/tasks/<id>.md`, which holds the plan: this is the "plan file"), `.claude/STATUS.md`, the relevant parts of `doc/` (the main reference) and `.claude/modules/`, and the code.

## 2. Implement

Follow the plan and `.claude/WORKING_AGREEMENT.md`. If the plan turns out to be wrong or incomplete:

- Small deviation: make the sensible choice and record it in the task file's **Decisions**.
- Big deviation: when interactive, ask. Unattended: skip the item (see below).

## 3. Test

Take `.claude/TEST.lock` while running tests and delete it afterwards (if someone else holds it, wait). Run the tests related to the task (see the commands in `CLAUDE.md`), and add or update tests as the plan says. Fix failures until they pass. Do not run the full battery here; that is `/test`.

## 4. Document

- Update the pages of `doc/` affected by the change (user guide, internals, interfaces).
- Update `.claude/modules/` only with gotchas, invariants, or things missing from `doc/`; never repeat what `doc/` covers.

## 5. Close the task

- Mark the task `[x]` and move its line to **Done** in `TASKS.md`, keeping its ID. If all subtasks of a parent are done, mark the parent done too.
- If fixing failures, remove the fixed entries from `.claude/FAILURE.md`.
- Commit to `master` with the message `<id>: <title>` (one commit per task), and push to GitHub.

Then move on to the next task, if any. At the end, give a short summary of what was done and anything the user should know.


## Unattended: `/dev --unattended <item> [note: <text>]`

Started by `./unattended.sh` (one interactive session per item, with nobody at the keyboard, while I sleep). It develops exactly one item under the queue rules below, with these overrides:

- **Nobody answers questions.** Never ask and never wait - skip tasks that require an answer. Skip the "outside the repo is ready?" question: if the plan's "Needs" lists something not confirmed in the plan, `STATUS.md` or `TASKS.md`, skip the item.
- **Skip instead of stopping.** Where the rules say to stop and ask me (design question, change outside the plan, missing plan file, ambiguous instruction, tests still failing after your own attempts, the ~45-minute limit, a push error), skip the item: run `git stash push -u -m "queue: <item> skipped"` if the tree has changes, delete `TEST.lock` if you took it, and record the item as SKIPPED. Never decide a question on my behalf to avoid skipping.
- **Dependencies.** Read `.claude/QUEUE_REPORT.md` first. If the item depends on an item recorded there as SKIPPED or FAILED (its plan or `TASKS.md` says it builds on it), skip it too, reason "depends on <item>".
- **Locks.** `DEV.lock` belongs to the driver: don't take, check or delete it. If `TEST.lock` is held by someone else, wait for it up to 30 minutes, checking every few minutes, then skip.
- **Run slow commands in the foreground.** Run `make`, `make test` and `make board-test` as plain foreground Bash calls (raise the timeout if needed). Don't start them in the background and poll with `until ! pgrep ...; do sleep; done` loops: that wastes up to 10 minutes per wait.
- **Board runs only where the host can't see the change.** If the item changes only code that host tests cover (pure `sdk/` widget or library code, with no kernel, program, window manager or build-file change), skip flashing and the board run, and say "no board run: host-only change" in the report. Otherwise run the board files the change touches, as in the rules above.
- **Report**: append to `.claude/QUEUE_REPORT.md` (never committed) one entry: `## <item>`, then a line starting `DONE <hash>` or `SKIPPED: <reason>`, then the tests run and their result, and the decisions and open questions. Write it last: the driver takes it as the end of the item and closes the session (for a skip: the exact question for me, the options you see, and the stash name). Just before writing it, run `scripts/notify-slack.sh` with `*Done*`/`*Skipped*`, the item plus a brief description of what was implemented (not the test results), or the reason (the driver also sends a push at the end).

- ### Arguments

- An item is either a task number (e.g. `8.10`, developed from its plan file) or an instruction in double quotes (e.g. `"fix the ping timeout in nc"`, developed from the instruction alone, with no plan file). Example: `/dev 8.10 "fix the ping timeout" 8.12`.
- Consecutive task numbers that share one plan file can be joined with `+` (e.g. `/dev 9.2.2+9.2.3 9.2.4`): developed in order, one commit per task, the shared plan file deleted in the last commit.
