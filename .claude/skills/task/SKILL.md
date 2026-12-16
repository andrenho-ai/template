---
name: task
description: Add, edit, move, split, block or remove tasks in TASKS.md, keeping IDs immutable and creating each task's file in .claude/tasks/.
argument-hint: "[what to do, e.g. 'add password reset under 3']"
---

# /task - manage tasks

Arguments: $ARGUMENTS

If no arguments were given, show a short summary of `TASKS.md` (pending blocks, counts by status, bugs) and ask what to do.

## Model

Check the model: Sonnet or Haiku are fine. Haiku is preferred. If this session runs another one, say so in one line and suggest /model sonnet (or /model haiku); don't block. On Haiku, a hard task (many documents at once, cross-references to rework, wording that needs judgment) waits for Sonnet: say so, ask for /model sonnet, and do not start it until the switch is made.

## Rules

- `TASKS.md` is only an index: `- [status] ID Title → [task](.claude/tasks/ID.md)`. All detail goes in the task file.
- Sections, in order: **Pending** (blocks/superfeatures), **Bugs** (always under `99`), **Far Future**, **Done**.
- Status markers: `[ ]` new, `[p]` planned, `[x]` done, `[!]` blocked.
- **IDs are immutable.** Never renumber a task, even when reordering or moving it to another section or parent.
- **Never reuse a number.** To find the next free number under a parent, check `TASKS.md`, every file in `.claude/tasks/`, and `.claude/archive/` (including `.claude/archive/tasks/`). The next number is one more than the highest ever used under that parent.
- A new top-level block gets the next free top-level number (skipping `99`, which is reserved for bugs).

## Operations

- **Add:** pick the next free ID, add the line to `TASKS.md` with `[ ]`, and create `.claude/tasks/<id>.md` from [task-template.md](task-template.md), with whatever the user said in **Notes**. Ask for missing essentials (what, why, acceptance criteria) only if they are not obvious.
- **Edit:** change the title in `TASKS.md` and/or the notes in the task file. If a `[p]` task's scope changes significantly, set it back to `[ ]` and tell the user it needs `/analyze` again.
- **Split:** add subtasks under the task (next free IDs under it). The parent stays.
- **Move / reorder:** move the line (and its subtasks) keeping all IDs.
- **Block / unblock:** set `[!]` and write the reason under **Blocked** in the task file, or restore the previous status.
- **Remove:** remove the line from `TASKS.md` and move the task file to `.claude/archive/tasks/`, adding a line in its **Decisions** saying why it was dropped. The number stays reserved.
- **Far Future:** tasks there follow the same ID rules.

## Other

- Don't propose or try to do any work besides managing tasks.

## Finish

Show the changed lines of `TASKS.md`. Commit to `master` with the message `Tasks: <short summary>` and push to GitHub.
