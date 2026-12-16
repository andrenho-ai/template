---
name: dev
description: Implement one or more planned tasks (or fix failures from .claude/FAILURES.md), run related tests, update doc/, mark the tasks done and commit each to master.
argument-hint: "[task IDs... | failures | description]"
disable-model-invocation: true
---

# /dev - implement tasks

Arguments: $ARGUMENTS

## 0. Decide what to work on

- **Task IDs** (e.g. `3.1 3.2.1`): work on each, in the given order.
- **`failures`**: fix the failures in `.claude/FAILURES.md`.
- **A description** that is not an ID: find the matching task in `TASKS.md`. If none matches, treat it as a small ad-hoc change, and say so in the commit message.
- **No arguments:** propose the next planned (`[p]`) task from `TASKS.md` and ask for confirmation.

For each task, before starting:

- If it is not `[p]` (not planned): when interactive, ask whether to run `/analyze` first or go ahead anyway; when unattended, do not implement it: say so and stop.
- If it is `[!]` (blocked), stop and show why.

## 1. Load context

Read the task file (`.claude/tasks/<id>.md`), `.claude/STATUS.md`, and the relevant parts of `doc/`, `.claude/modules/` and the code.

## 2. Implement

Follow the plan and `.claude/WORKING_AGREEMENT.md`. If the plan turns out to be wrong or incomplete:

- Small deviation: make the sensible choice and record it in the task file's **Decisions**.
- Big deviation: when interactive, ask; when unattended, mark the task `[!]`, explain under **Blocked**, commit what is safe, and stop.

## 3. Test

Run the tests related to the task (see the commands in `CLAUDE.md`), and add or update tests as the plan says. Fix failures until they pass. Do not run the full battery here; that is `/test`.

## 4. Document

- Update the pages of `doc/` affected by the change (user guide, internals, interfaces).
- Update `.claude/modules/` only with gotchas, invariants, or things missing from `doc/`.

## 5. Close the task

- Mark the task `[x]` and move its line to **Done** in `TASKS.md` (keeping its ID). If all subtasks of a parent are done, ask (or, unattended, decide) whether the parent is done too.
- If fixing failures, remove the fixed entries from `.claude/FAILURES.md`.
- Commit to `master` with the message `<id>: <title>` (one commit per task), and push to GitHub.

Then move on to the next task, if any. At the end, give a short summary of what was done and anything the user should know.
