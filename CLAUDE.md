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
- `.claude/STATUS.md` - where the project is right now. Read it at the start of a session.
- `.claude/FAILURES.md` - failures from the last full test run.
- `doc/` - user documentation (usage, internals, interfaces). This is the main reference on how the software works.
- `.claude/modules/` - short notes per module: gotchas, invariants, and anything missing from `doc/`.
- `.claude/archive/` - old information; only read it when looking for history.

## Rules

- **Who edits what:** `.claude/NEXT.txt` is edited only by the user. `TASKS.md` is edited mostly through `/task` and `/bug`. Everything else is Claude's.
- **Task IDs are immutable.** Never renumber a task, never reuse a number. New tasks get the next free number under their parent; bugs go under `99`.
- **Task status markers:** `[ ]` new, `[p]` planned, `[x]` done, `[!]` blocked.
- **Commits:** every change is committed directly to `master` with the task ID in the message (e.g. `3.4.5: Add rate limiting`), then pushed to GitHub.
- **Unattended mode:** when running non-interactively, never ask questions. If something needs the user's input, record it in the task file, mark the task `[!]`, and stop.
