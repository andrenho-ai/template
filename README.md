# New AI project template

Template for new AI projects.

Use the skill `/startup` to set up this project for the first time. It will ask for the information it needs.

## Who edits what

| File | Edited by |
|---|---|
| `.claude/NEXT.txt` | The user, by hand (the one exception inside `.claude/`) |
| `TASKS.md` | Mostly through `/task` and `/bug`; `/analyze`, `/dev` and `/handoff` update statuses and move entries; the user can also edit it by hand |
| Everything else (`CLAUDE.md`, `.claude/`, `doc/`) | Claude |

## Tasks

All tasks are listed in [TASKS.md](TASKS.md). This file is only an index: each entry has an ID, a short title, a status and a link to its task file. The status is kept only here, not in the task file. Every other detail about a task lives in its task file (see below).

`TASKS.md` has four sections:

1. **Pending** - work to be done, organized in blocks (superfeatures). Tasks can be divided into subtasks (and sub-subtasks, etc.).
2. **Bugs** - known bugs, added with `/bug`. All bugs live under the reserved top-level number `99` (`99.1`, `99.2`, ...), so they stay separate from feature blocks.
3. **Far Future** - ideas that are not planned yet.
4. **Done** - completed tasks. `/dev` moves tasks here when they are completed, and `/handoff` keeps the 10 most recent and moves older ones to `.claude/archive/`.

### Task IDs

Tasks are numbered hierarchically (`3`, `3.4`, `3.4.5`), optionally with a letter suffix when a task is split (`12.3b` -> `12.3b1`, `12.3b2`), and **IDs are immutable**: once assigned, an ID never changes, even if the task is reordered, moved to another section, or archived. New tasks get the next free number under their parent, and numbers of deleted tasks are never reused. This keeps references from `.claude/NEXT.txt`, task files and commits valid.

### Task status

Each task carries a status marker:

| Marker | Meaning |
|---|---|
| `[ ]` | New - created, not analyzed yet |
| `[p]` | Planned - `/analyze` is complete and the task file has a plan |
| `[x]` | Done |
| `[!]` | Blocked - the reason is in the task file |

Example:

```markdown
## Pending

### 3. User accounts
- [p] 3.1 Sign-up form → [task](.claude/tasks/3.1.md)
- [ ] 3.2 Password reset → [task](.claude/tasks/3.2.md)
  - [ ] 3.2.1 Reset email template → [task](.claude/tasks/3.2.1.md)
  - [!] 3.2.2 Rate limiting → [task](.claude/tasks/3.2.2.md)

## Bugs
- [ ] 99.1 Login fails with uppercase emails → [task](.claude/tasks/99.1.md)
```

### Task files

Each task has one file, `.claude/tasks/<id>.md`, created together with the task, which holds everything about it: the notes collected when the task was created, the plan written by `/analyze`, and any decisions made during development.

## Workflow

The workflow is `CREATE TASK -> ANALYZE -> DEVELOP -> FULL TEST`:

* `/task` manages tasks and adds new ones to `TASKS.md`, creating the task file with any initial notes. `/bug` does the same, but puts the task under Bugs.
* `/analyze [task]` plans the task through a discussion/interview with the user. When it is complete, the plan is written to the task file and the task is marked `[p]`.
* `/dev [tasks...]` implements the tasks, based on their plans (an ID with subtasks means its pending subtasks). After development, the tests related to the task are run and fixed if necessary, and the user docs in `doc/` are updated. Each task is committed directly to `master`, with the task ID in the commit message, and pushed to GitHub. When a task is complete, the user is notified with a brief description of what was implemented.
* `/test` runs the full test battery and notifies the user with the result. Failures are recorded in `.claude/FAILURE.md`, and can be fixed with `/dev failures`.

Other skills:

* `/handoff` updates any pending documentation. It is meant to be used at the end of a large session. It also moves things that are no longer relevant (including old Done tasks) to `.claude/archive/`.
* `/docs` reviews and reorganizes the user documentation in `doc/`.

All skills that change files commit directly to `master` and push to GitHub.

## Sessions and locks

Sessions have a type: PLAN (`/task`, `/bug`, `/analyze`), DEVELOP (`/dev`), TEST (`/test`) and DOCUMENTATION (`/docs`, `/handoff`).

* Documents (task files, status, plans, open questions) may be changed by several sessions in parallel.
* Development is never parallel: it is guarded by `.claude/DEV.lock`. Test runs are guarded by `.claude/TEST.lock`.
* A lock held by someone else, even one left by a session that ended, is removed only with the user's OK.
* Failing tests come first: they are fixed before new work starts.

See `.claude/WORKING_AGREEMENT.md` for the full rules.

## Unattended work

`./unattended.sh` runs work unattended, using the queue in `.claude/NEXT.txt`. This file is local to each machine and is not committed (it is listed in `.gitignore`). The script holds `.claude/DEV.lock` for the whole run, and refuses to start if the lock is already held.

`.claude/NEXT.txt` contains one item per line:

* a task ID (`8.10`), or consecutive task IDs joined with `+` (`9.2.2+9.2.3`) to develop them in the same session;
* an instruction in double quotes (`"fix the ping timeout"`), developed from the instruction alone;
* a command such as `/test` or `/handoff`, run as-is.

Task IDs and instructions run as `/dev --unattended <item>`, each in a fresh session. Lines starting with `#` are ignored as comments (comments must be on their own line), and when the script reaches a line with `stop`, it does not continue past it. The file is re-read before every item, so it can be edited while a task is running.

Nobody answers questions during an unattended run, so **items are skipped instead of stopping the run**:

* A task ID that is not planned (`[p]`) is skipped before starting Claude: `/analyze` is an interactive interview and cannot run unattended.
* Inside `/dev`, anything that would need the user (a design question, a change outside the plan, tests still failing, ...) makes Claude stash its changes and skip the item. Items that depend on a skipped item are skipped too.

Claude appends an entry for each item to `.claude/QUEUE_REPORT.md` (not committed): `DONE <hash>` or `SKIPPED: <reason>`, the tests run, decisions and open questions; for a skip, the exact question for the user and the stash name. Items reported as `DONE` (or commands that succeed) are removed from the queue; skipped items stay in it.

Notifications are sent through `scripts/notify-slack.sh`: `/dev` sends one when it completes (or skips) an item, with a brief description of what was implemented, and `/test` sends one with the test result. The script also notifies when it skips an item itself (task not planned, or no report from Claude).

Each run is logged to `.claude/logs/` (not committed). By default Claude runs with `--permission-mode auto`; set `CLAUDE_FLAGS` to change it.

Example:

```
# tonight
3.1
# 3.2.1 is not planned yet ([ ]): it will be skipped, and the user notified
3.2.1
9.2.2+9.2.3
"fix the ping timeout"
/test
stop
/handoff
```

## Files

* `CLAUDE.md` - entry point for Claude; imports `.claude/WORKING_AGREEMENT.md`
* `TASKS.md` - task index (see above)
* `doc/` - user documentation (see below)
* `.claude/NEXT.txt` - unattended work queue, edited by the user; not committed (see above)
* `.claude/tasks/` - one file per task: notes, plan and decisions
* `.claude/STATUS.md` - what's done and what's next, plus decisions in progress and blockers. Read at the start of every session.
* `.claude/FAILURE.md` - failed tests from the last `/test` run
* `.claude/OPEN_QUESTIONS.md` - unresolved decisions: the question, the provisional choice, and where it lives in the code/tests
* `.claude/QUEUE_REPORT.md` - report of unattended runs; not committed
* `.claude/DEV.lock`, `.claude/TEST.lock` - locks for development and test runs; not committed
* `.claude/WORKING_AGREEMENT.md` - principles on how to design and implement the work
* `.claude/modules/` - short notes on each module for Claude: gotchas, invariants, and anything missing from `doc/`. It does not repeat what `doc/` already covers.
* `.claude/logs/` - logs of unattended runs; not committed
* `.claude/archive/` - archived information that Claude no longer uses in daily tasks, including old Done tasks
* `.claude/skills/` - the skills described above
* `scripts/notify-slack.sh` - sends notifications to Slack

Claude can create other files in the `.claude/` directory that are not in this list.

The `doc/` directory contains Claude-generated documentation for the user: (1) how to use the software as an end user, (2) internals, and (3) interface documentation. Claude itself can and should use this documentation to understand how the software works; it is the main reference, and `.claude/modules/` only complements it.
