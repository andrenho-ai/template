---
name: dev
description: Implement one or more planned tasks (or fix failures from .claude/FAILURE.md), run related tests, update doc/, mark the tasks done and commit each to master.
argument-hint: "[--unattended] [items...]"
disable-model-invocation: true
---

# /dev - implement tasks

## Track and model

- **Track:** DEVELOP.
- **Model:** The model recommended in the task's plan (**Model** in the task file). Interactive: if this session runs another model, say so in one line and suggest the `/model` switch; don't block. If several tasks recommend different models, use the strongest. For `failures` and instructions with no task file: Sonnet. Unattended: `unattended.sh` picks the model.

Arguments: $ARGUMENTS

If $ARGUMENTS starts with `--unattended`, follow the Unattended section below as well. If $ARGUMENTS is empty, make this session a DEVELOP session: changing code, programs, tests and build files. Follow this skill for the rest of the session and never act outside it. Never parallel. (The master .claude/WORKING_AGREEMENT.md is already loaded by CLAUDE.md.)

## Arguments

Items, separated by spaces (e.g. `/dev 8.10 "fix the ping timeout" 8.12`):

- **A task ID** (e.g. `8.10`): developed from the plan in its task file (`.claude/tasks/<id>.md`). An ID of a task with subtasks means its pending subtasks, in order. Unattended, a task ID may be followed by `note: <text>` (see below).
- **Consecutive task IDs joined with `+`** (e.g. `9.2.2+9.2.3`): developed in the same session, in order, each from its own task file, one commit per task. Tasks already done (`[x]`) are skipped, so a partly done item can simply be run again.
- **`failures`**: fix the failures in `.claude/FAILURE.md` (written by `/test`).
- **An instruction** (in double quotes, e.g. `"fix the ping timeout in nc"`): developed from the instruction alone, with no task file. The commit message starts with `ad-hoc:`.
- **No items:** a DEVELOP session (see above). Propose the next planned (`[p]`) task from `TASKS.md` and ask for confirmation.

## 0. Before starting

**Failing tests come first.** If `.claude/FAILURE.md` lists failures, fix them before any other item (as if `failures` came first), with their own commit. If they can't be fixed: when interactive, stop and tell me; unattended, skip the item.

**Development is never parallel.** In an interactive session, take `.claude/DEV.lock` before changing code (write the date and the task in it) and delete it at the end of the session. If it is held by someone else, stop and tell me: it is removed only with my OK. (In unattended mode the lock belongs to the driver; see below.)

For each task:

- If it is `[x]` (done), skip it and say so.
- If it is `[!]` (blocked), do not implement it: show why it is blocked. Unattended: skip it.
- If it is `[ ]` (not planned): when interactive, ask whether to run `/analyze` first or go ahead anyway. Unattended: skip it.

## 1. Load context

Read the task file (`.claude/tasks/<id>.md`, which holds the plan), `.claude/STATUS.md`, the relevant parts of `doc/` (the main reference) and `.claude/modules/`, and the code.

## 2. Implement

Follow the plan and `.claude/WORKING_AGREEMENT.md`. If the plan turns out to be wrong or incomplete:

- Small deviation: make the sensible choice and record it in the task file's **Decisions**. If it is a provisional choice that I should confirm, also add it to `.claude/OPEN_QUESTIONS.md`.
- Big deviation: when interactive, ask. Unattended: skip the item (see below).

## 3. Test

Take `.claude/TEST.lock` while running tests and delete it afterwards. If someone else holds it, wait up to 30 minutes, checking every few minutes; then, when interactive, stop and tell me; unattended, skip the item.

Run the tests related to the task (see the commands in `CLAUDE.md`), and add or update tests as the plan says. Fix failures until they pass. Do not run the full battery here; that is `/test`.

## 4. Document

- Update the pages of `doc/` affected by the change (user guide, internals, interfaces).
- Update `.claude/modules/` only with gotchas, invariants, or things missing from `doc/`; never repeat what `doc/` covers.

## 5. Close the task

- Mark the task `[x]` and move its line to **Done** in `TASKS.md`, keeping its ID. If all subtasks of a parent are done, mark the parent done too.
- If fixing failures, remove the fixed entries from `.claude/FAILURE.md`.
- Update `.claude/STATUS.md`: add the task to **Done recently** and update **Next**.
- Commit to `master` with the message `<id>: <title>` (one commit per task), then `git pull --rebase --autostash` and push to GitHub. If the pull conflicts: when interactive, stop and tell me; unattended, see below.
- Notify me: run `scripts/notify-slack.sh "*Done* <id>: <brief description of what was implemented>"`.

Then move on to the next task, if any. At the end, give a short summary of what was done and anything the user should know.

## Unattended: `/dev --unattended <item> [note: <text>]`

Started by `./unattended.sh`, one interactive session per item (in its own tmux window, with Remote Control on), with nobody at the keyboard, while I sleep. A `note:` after the item is my instruction for that item: follow it as if I had said it. It develops exactly one item under the rules above, with these overrides:

- **Nobody answers questions.** Never ask and never wait - skip tasks that require an answer.
- **Skip instead of stopping.** Where the rules say to stop and ask me (design question, change outside the plan, task not planned, ambiguous instruction, tests still failing after your own attempts, failures in `FAILURE.md` that can't be fixed), skip the item: run `git stash push -u -m "queue: <item> skipped"` if the tree has changes, delete `TEST.lock` if you took it, and record the item as SKIPPED. Put the question for me in `.claude/OPEN_QUESTIONS.md`. Never decide a question on my behalf to avoid skipping.
- **Push errors.** If the pull before pushing conflicts, run `git rebase --abort`, keep the commit local, and report the item as `DONE <hash> (not pushed: pull conflict)`. The work is done; I will resolve the conflict.
- **Dependencies.** Read `.claude/QUEUE_REPORT.md` first (it only has this run's entries). If the item depends on an item recorded there as SKIPPED or FAILED (its plan or `TASKS.md` says it builds on it), skip it too, reason "depends on <item>".
- **Locks.** `DEV.lock` belongs to the driver: don't take, check or delete it.
- **Run slow commands in the foreground.** Run builds and tests (the commands in `CLAUDE.md`) as plain foreground Bash calls (raise the timeout if needed). Don't start them in the background and poll with `until ! pgrep ...; do sleep; done` loops: that wastes up to 10 minutes per wait.
- **Report**: append to `.claude/QUEUE_REPORT.md` (never committed) one entry: `## <item>`, then a line starting `DONE <hash>` (for `+` items, all hashes, space-separated) or `SKIPPED: <reason>` (for `+` items, also list the tasks that were done, with their hashes), then the tests run and their result, and the decisions made. For a skip, add the exact question for me, the options you see, and the stash name. Write it last: the driver takes it as the end of the item, closes the session, and reads it to decide what to do with the item. Just before writing it, notify me: run `scripts/notify-slack.sh` with `*Done*` and the item plus a brief description of what was implemented (not the test results), or `*Skipped*` and the item plus the reason.
