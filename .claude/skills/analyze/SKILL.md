---
name: analyze
description: Plan a task through a discussion/interview with the user, write the plan into the task file, and mark the task as planned [p].
argument-hint: "[task ID]"
disable-model-invocation: true
---

# /analyze - plan a task

Task: $ARGUMENTS

This skill is interactive. It cannot run unattended: if there is no user to answer, stop and say so.

## 1. Load context

- Find the task in `TASKS.md` and read `.claude/tasks/<id>.md`. If the ID does not exist, say so and stop.
- If the task has subtasks, ask whether to plan the parent as a whole or each subtask (each subtask gets its own plan in its own file).
- Read `.claude/STATUS.md`, the relevant parts of `doc/` and `.claude/modules/`, and the code the task will touch.

## 2. Interview

Discuss the task with the user until the plan is clear. Cover, as needed:

- The goal and the acceptance criteria.
- Approach, and alternatives worth considering (give a recommendation).
- Edge cases, error handling, compatibility.
- Tests that will prove it works.
- Docs that need to change.
- What is explicitly out of scope.

Ask a few questions at a time, not a long list. Do not ask what you can find out from the code.

If the task turns out to be too big, propose splitting it into subtasks (using the `/task` rules) and plan those instead.

## 3. Write the plan

Replace the **Plan** section of the task file with: Goal, Approach, Steps, Files affected, Tests, Docs to update, Out of scope. Add the important decisions, with the date, to **Decisions**.

The plan must be detailed enough for `/dev` to implement it unattended, without asking questions.

## 4. Update the task

- In `TASKS.md`, set the task to `[p]` and make sure it links to its task file.
- Commit to `master` with the message `<id>: Plan <title>` and push to GitHub.
