# {{PROJECT_NAME}}

{{ONE_PARAGRAPH_DESCRIPTION}}

@.claude/WORKING_AGREEMENT.md

## Stack and commands

- Language / stack: {{STACK}}
- Build: `{{BUILD_COMMAND}}`
- Run: `{{RUN_COMMAND}}`
- Full test suite: `{{TEST_COMMAND}}`
- Tests for a single module/file: `{{SINGLE_TEST_COMMAND}}`

## Where things are

- `TASKS.md` - task index. Details of each task are in `.claude/tasks/<id>.md`.
- `.claude/STATUS.md` - what's done and what's next. Read it at the start of a session.
- `.claude/FAILURE.md` - failures from the last full test run.
- `.claude/OPEN_QUESTIONS.md` - unresolved decisions with their provisional choice: the single place for open questions.
- `.claude/QUEUE_REPORT.md` - report of the current/last unattended run (not committed).
- `doc/` - user documentation (usage, internals, interfaces). This is the main reference on how the software works.
- `.claude/modules/` - short notes per module: gotchas, invariants, and anything missing from `doc/`.
- `.claude/archive/` - old information; only read it when looking for history.

## Rules

- **Who edits what:** `.claude/NEXT.txt` is edited only by the user (never by Claude, except `unattended.sh` removing concluded items). `TASKS.md` is edited mostly through `/task` and `/bug`; `/analyze`, `/dev` and `/handoff` update statuses and move entries, and the user may edit it by hand. Everything else is Claude's.
- **Task IDs are immutable.** Never renumber a task, never reuse a number. IDs are numbers separated by dots; a split task gets subtasks one level down (`12.3` -> `12.3.1`). New tasks get the next free number under their parent; bugs go under `99`.
- **Task status markers:** `[ ]` new, `[p]` planned, `[x]` done, `[!]` blocked. The status lives only in `TASKS.md`. Every task has a task file in `.claude/tasks/` from the moment it is created.
- **Commits:** every change is committed directly to `master`, with the task ID in the message when there is one (e.g. `3.4.5: Add rate limiting`), then `git pull --rebase --autostash` and pushed to GitHub. If the pull conflicts, stop and tell the user (unattended: see `/dev`).
- **Session types (tracks):** STARTUP (`/startup`), PLAN (`/analyze`), DEVELOP (`/dev`), TEST (`/test`) and DOC (`/task`, `/bug`, `/handoff`, `/docs`). Each skill states its track and recommended model; `/help-dev` lists them. Documents may be changed by parallel sessions; development is never parallel and is guarded by `.claude/DEV.lock`; test runs are guarded by `.claude/TEST.lock`. See `.claude/WORKING_AGREEMENT.md`.
- **Unattended mode:** `unattended.sh` runs `/dev --unattended <item>` once per queued item. Never ask questions: skip instead (see the Unattended section of the `/dev` skill), and report in `.claude/QUEUE_REPORT.md`.
