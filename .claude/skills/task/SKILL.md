---
name: task
description: Add, edit, move, split, block or remove tasks in TASKS.md, keeping IDs immutable and creating each task's file in .claude/tasks/.
argument-hint: "[what to do, e.g. 'add password reset under 3']"
---

# /task - manage tasks

## Track and model

- **Track:** DOC.
- **Model:** Haiku preferred, Sonnet if needed. If this session runs another model, say so in one line and suggest `/model haiku` (or `/model sonnet`); don't block. On Haiku, a hard task (many documents at once, cross-references to rework, wording that needs judgment) waits for Sonnet: say so, ask for `/model sonnet`, and do not start it until the switch is made.

Arguments: $ARGUMENTS

If no arguments were given, show a short summary of `TASKS.md` (pending blocks, counts by status, bugs) and ask what to do.

## Rules

- `TASKS.md` is only an index. Every task, from the moment it is created, has a task file and a line in the form `- [status] ID Title → [task](.claude/tasks/ID.md)`. All detail (notes, plan, decisions) goes in the task file, never in `TASKS.md`.
- Sections, in order:
  1. **Pending** - work to be done, organized in blocks (superfeatures). Tasks can have subtasks, sub-subtasks, etc.
  2. **Bugs** - known bugs, always under `99` (see `/bug`).
  3. **Far Future** - ideas that are not planned yet.
  4. **Done** - completed tasks (moved there by `/dev`; old ones archived by `/handoff`).
- Status markers: `[ ]` new (not analyzed yet), `[p]` planned (`/analyze` is complete), `[x]` done, `[!]` blocked (reason in the task file). The status lives **only** in `TASKS.md`, not in the task file.
- Other skills also update `TASKS.md`: `/analyze` sets `[p]`, `/dev` sets `[x]` and moves the task to Done, `/handoff` archives old Done entries. The user can also edit it by hand.

## Task IDs

- IDs are hierarchical numbers separated by dots (`3`, `3.4`, `3.4.5`); a split task gets subtasks one level down (`12.3` -> `12.3.1`, `12.3.2`). IDs are **immutable**: once assigned, an ID never changes, even if the task is reordered, moved to another section or parent, or archived. They are referenced from `.claude/NEXT.txt`, task files and commit messages.
- **Never reuse a number**, not even of a deleted task. To find the next free number under a parent, check `TASKS.md`, every file in `.claude/tasks/`, and `.claude/archive/` (including `.claude/archive/TASKS_DONE.md` and `.claude/archive/tasks/`). The next number is one more than the highest ever used under that parent.
- A new top-level block gets the next free top-level number, skipping `99`, which is reserved for bugs.
- Tasks in **Far Future** are numbered the same way: under the block they belong to, or as a new top-level number.

## Operations

- **Add:** pick the next free ID, add the line to `TASKS.md` with `[ ]`, and create `.claude/tasks/<id>.md` from [task-template.md](task-template.md), with whatever the user said in **Notes**. Ask for missing essentials (what, why, acceptance criteria) only if they are not obvious.
- **Edit:** change the title in `TASKS.md` and/or the notes in the task file. If a `[p]` task's scope changes significantly, set it back to `[ ]` and tell the user it needs `/analyze` again.
- **Split:** add subtasks under the task (next free IDs under it), each with its own task file. The parent stays.
- **Move / reorder:** move the line (and its subtasks) keeping all IDs.
- **Block / unblock:** set `[!]` and write the reason under **Blocked** in the task file; to unblock, clear **Blocked** and restore `[p]` if the task has a plan, or `[ ]` if not.
- **Remove:** remove the line from `TASKS.md` and move the task file to `.claude/archive/tasks/`, adding a line in its **Decisions** saying why it was dropped. The number stays reserved.

## Unattended mode

If running unattended (see `CLAUDE.md`), do not ask questions: record what is known in the task file, put the open questions in `.claude/OPEN_QUESTIONS.md`, and continue.

## Other

- Don't propose or try to do any work besides managing tasks.

## Finish

Show the changed lines of `TASKS.md`. Commit to `master` with the message `Tasks: <short summary>` (or `<id>: <summary>` for a single task) and push to GitHub.
