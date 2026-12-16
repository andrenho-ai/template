# New AI project template

Template for new AI projects.

Use the skill `/startup` to set up this project for the first time. It will ask for the information it needs.

## Who edits what

| File | Edited by |
|---|---|
| `.claude/NEXT.txt` | The user, by hand (the one exception inside `.claude/`) |
| `TASKS.md` | Mostly through `/task` and `/bug`; `/analyze`, `/dev` and `/handoff` update statuses and move entries; the user can also edit it by hand |
| `.claude/WORKING_AGREEMENT.md` | The user (same for every project; Claude only proposes changes) |
| Everything else (`CLAUDE.md`, `.claude/`, `doc/`) | Claude |

## Tasks

All tasks are listed in [TASKS.md](TASKS.md). This file is only an index: each entry has an ID, a short title, a status and a link to its task file. The status is kept only here, not in the task file. Every other detail about a task lives in its task file (see below).

`TASKS.md` has four sections:

1. **Pending** - work to be done, organized in blocks (superfeatures). Tasks can be divided into subtasks (and sub-subtasks, etc.).
2. **Bugs** - known bugs, added with `/bug`. All bugs live under the reserved top-level number `99` (`99.1`, `99.2`, ...), so they stay separate from feature blocks.
3. **Far Future** - ideas that are not planned yet.
4. **Done** - completed tasks. `/dev` moves tasks here when they are completed, and `/handoff` keeps the 10 most recent and moves older ones to `.claude/archive/`.

### Task IDs

Tasks are numbered hierarchically (`3`, `3.4`, `3.4.5`); a split task gets subtasks one level down (`12.3` -> `12.3.1`, `12.3.2`). **IDs are immutable**: once assigned, an ID never changes, even if the task is reordered, moved to another section, or archived. New tasks get the next free number under their parent, and numbers of deleted tasks are never reused. This keeps references from `.claude/NEXT.txt`, task files and commits valid.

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
* `/dev [items...]` implements tasks, based on their plans (an ID with subtasks means its pending subtasks), or an instruction given in quotes, from the instruction alone. After development, the tests related to the task are run and fixed if necessary, and the user docs in `doc/` are updated. Each task is committed directly to `master`, with the task ID in the commit message, and pushed to GitHub. When a task is complete, `.claude/STATUS.md` is updated and the user is notified with a brief description of what was implemented.
* `/test` runs the full test battery and notifies the user with the result. Failures are recorded in `.claude/FAILURE.md`, and can be fixed with `/dev failures`.

Other skills:

* `/handoff` updates any pending documentation. It is meant to be used at the end of a large session. It also moves things that are no longer relevant (including old Done tasks) to `.claude/archive/`.
* `/docs` reviews and reorganizes the user documentation in `doc/`.
* `/help-dev` lists all the skills, with their track and model.

All skills that change files commit directly to `master` and push to GitHub.

### Tracks and models

| Skill | Track | Model |
|---|---|---|
| `/startup` | STARTUP | Opus or above |
| `/task`, `/bug` | DOC | Haiku preferred, Sonnet if needed |
| `/analyze` | PLAN | Opus or above; the plan recommends a model for `/dev` |
| `/dev` | DEVELOP | The model recommended in the task's plan (Sonnet for `failures` and instructions) |
| `/test` | TEST | Haiku |
| `/handoff` | DOC | Sonnet |
| `/docs` | DOC | Opus or Sonnet |
| `/help-dev` | - | Any (Haiku is enough) |

Each skill checks the model it runs on; if it is not the recommended one, it says so and suggests the `/model` switch, without blocking. In unattended runs, `unattended.sh` passes the recommended model to Claude.

## Sessions and locks

Sessions have a type (a *track*): STARTUP (`/startup`), PLAN (`/analyze`), DEVELOP (`/dev`), TEST (`/test`) and DOC (`/task`, `/bug`, `/handoff`, `/docs`).

* Documents (task files, status, open questions) may be changed by several sessions in parallel.
* Development is never parallel: it is guarded by `.claude/DEV.lock`. Test runs are guarded by `.claude/TEST.lock`.
* A lock held by someone else, even one left by a session that ended, is removed only with the user's OK.
* Failing tests come first: `/dev` fixes the failures in `.claude/FAILURE.md` before any other work.

See `.claude/WORKING_AGREEMENT.md` for the full rules.

## Unattended work

`./unattended.sh` runs work unattended, using the queue in `.claude/NEXT.txt`. This file is local to each machine and is not committed (it is listed in `.gitignore`). The script holds `.claude/DEV.lock` for the whole run, and refuses to start if the lock is already held.

`.claude/NEXT.txt` contains one item per line:

* a task ID (`8.10`), or consecutive task IDs joined with `+` (`9.2.2+9.2.3`) to develop them in the same session;
* `failures`, to fix the failures in `.claude/FAILURE.md`;
* an instruction (`fix the ping timeout`, with or without double quotes), developed from the instruction alone;
* a command such as `/test` or `/handoff`, run as-is.

Task IDs, `failures` and instructions run as `/dev --unattended <item>`, each in a fresh session. Lines starting with `#` are ignored as comments (comments must be on their own line), and when the script reaches a line with `stop`, it does not continue past it. The file is re-read before every item, so it can be edited while a task is running.

Nobody answers questions during an unattended run, so **items are skipped instead of stopping the run**:

* A task ID that is not planned (`[p]`) is skipped before starting Claude: `/analyze` is an interactive interview and cannot run unattended. For a task with subtasks, its pending subtasks must be planned. Tasks already done are removed from the queue.
* Inside `/dev`, anything that would need the user (a design question, a change outside the plan, tests still failing, ...) makes Claude stash its changes, write the question in `.claude/OPEN_QUESTIONS.md`, and skip the item. Items that depend on a skipped item are skipped too.
* If pushing fails because of a conflict, the commit is kept locally and the item counts as done; the user resolves the conflict.

Claude appends an entry for each item to `.claude/QUEUE_REPORT.md` (not committed). The report is started fresh on every run; the previous one is moved to `.claude/logs/`. Each entry has `DONE <hash>` or `SKIPPED: <reason>`, the tests run, decisions and open questions; for a skip, the exact question for the user and the stash name. Items reported as `DONE` (or commands that succeed) are removed from the queue; skipped items stay in it.

Notifications are sent through `scripts/notify-slack.sh`: `/dev` sends one when it completes (or skips) an item, with a brief description of what was implemented, and `/test` sends one with the test result. The script also notifies when it skips an item itself (task not planned, or no report from Claude).

Each run is logged to `.claude/logs/` (not committed). By default Claude runs with `--permission-mode auto`; set `CLAUDE_FLAGS` to change it.

Example:

```
# tonight
3.1
# 3.2.1 is not planned yet ([ ]): it will be skipped, and the user notified
3.2.1
9.2.2+9.2.3
fix the ping timeout
failures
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
* `.claude/OPEN_QUESTIONS.md` - unresolved decisions, the single place for open questions: the question, the provisional choice, and where it lives in the code/tests
* `.claude/QUEUE_REPORT.md` - report of the current/last unattended run; not committed (older ones are in `.claude/logs/`)
* `.claude/DEV.lock`, `.claude/TEST.lock` - locks for development and test runs; not committed
* `.claude/WORKING_AGREEMENT.md` - the user's principles on how to design and implement the work, the same for every project
* `.claude/modules/` - short notes on each module for Claude: gotchas, invariants, and anything missing from `doc/`. It does not repeat what `doc/` already covers.
* `.claude/logs/` - logs of unattended runs; not committed
* `.claude/archive/` - archived information that Claude no longer uses in daily tasks, including old Done tasks
* `.claude/skills/` - the skills described above
* `scripts/notify-slack.sh` - sends notifications to Slack

Claude can create other files in the `.claude/` directory that are not in this list.

The `doc/` directory contains Claude-generated documentation for the user: (1) how to use the software as an end user, (2) internals, and (3) interface documentation. Claude itself can and should use this documentation to understand how the software works; it is the main reference, and `.claude/modules/` only complements it.
