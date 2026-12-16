---
name: bug
description: Register a bug as a task under the Bugs section (ID 99.x) of TASKS.md, with a task file describing how to reproduce it.
argument-hint: "[bug description]"
---

# /bug - register a bug

## Track and model

- **Track:** DOC.
- **Model:** Haiku preferred, Sonnet if needed (same rule as `/task`).

Bug: $ARGUMENTS

Follow the rules of the `/task` skill (`.claude/skills/task/SKILL.md`): immutable IDs that are never reused, one task file per task created from the template, status `[ ]`, the line format with the link to the task file. The differences:

- The task goes under the **Bugs** section, with ID `99.<next free number>` (checking `TASKS.md`, `.claude/tasks/` and `.claude/archive/`, as in `/task`).
- In the task file's **Notes**, record:
  - What happens, and what was expected.
  - Steps to reproduce, if known.
  - Error messages / logs, if any.
  - Related task or failing test (`.claude/FAILURE.md`), if any.
- If the description is too vague to reproduce, ask the user one or two questions first. If running unattended (see `CLAUDE.md`), do not ask: put the open questions in `.claude/OPEN_QUESTIONS.md`.
- If the cause is obvious from a quick look at the code, note the suspected location (`file:line`), but do not fix it here: fixing is done with `/analyze` and `/dev`, like any other task.

Commit to `master` with the message `99.<n>: Register bug <title>` and push to GitHub.
