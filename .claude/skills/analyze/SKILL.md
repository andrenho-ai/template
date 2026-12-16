---
name: analyze
description: Plan a task through a discussion/interview with the user, write the plan into the task file, and mark the task as planned [p].
argument-hint: "[task ID]"
disable-model-invocation: true
---

# /analyze - plan a task

## Track and model

- **Track:** PLAN.
- **Model:** Opus or above. If this session runs another model, say so in one line and suggest `/model opus`; don't block. The plan recommends the model for `/dev` (see step 3).

Task: $ARGUMENTS

This skill is an interactive interview, so it cannot run unattended. If running unattended, do nothing and say so.

## Iterative process
- Work iteratively: make something work first, refine later -- propose new tasks if necessary.
- For every important request, interview me **one question at a time** before acting, or group related/small questions.
- Each interview question starts with a short background: what the thing is and why it's being asked.
- Only major decisions (interfaces, module structure, infrastructure, new dependencies) get a
  question of their own, one at a time.
- Minor and medium choices go in **one defaults sheet** at the end of the interview: numbered
  items with my pick, so Andre answers "ok" or "change 3 to ...". Each item gets one line of
  background, not a paragraph. (Each turn resends the whole context, so fewer turns save tokens.)
- Prefer asking me over deciding yourself on anything major.
- When the interview is over, say so explicitly (e.g. "No more questions, writing the plan
  now.") so I know I can step away.

## 1. Load context

- Find the task in `TASKS.md` and read `.claude/tasks/<id>.md`. If the ID does not exist, say so and stop. If the task has no task file yet (e.g. added to `TASKS.md` by hand), create it from `.claude/skills/task/task-template.md` and add the link in `TASKS.md`.
- If the task is `[x]` (done), ask whether it really needs re-planning. If it is `[!]` (blocked), start by discussing how to unblock it. If it is already `[p]`, review and refine the existing plan instead of starting over.
- If the task has subtasks, ask whether to plan the parent as a whole or each subtask (each subtask gets its own plan in its own file).
- Read `.claude/STATUS.md`, the relevant parts of `doc/` (the main reference) and `.claude/modules/`, and the code the task will touch.

## 2. Interview

Discuss the task with the user until the plan is clear. Cover, as needed:

- The goal and the acceptance criteria.
- Approach, and alternatives worth considering (give a recommendation).
- Edge cases, error handling, compatibility.
- Tests that will prove it works.
- Docs that need to change.
- What is explicitly out of scope.

Follow the iterative process above (one question at a time; minor choices in one defaults sheet). Do not ask what you can find out from the code. Follow `.claude/WORKING_AGREEMENT.md`.

If the task turns out to be too big, propose splitting it into subtasks (using the `/task` rules) and plan those instead.

Size: a task is 30-60 minutes of DEVELOP work in one layer (each layer is its own
  subtask), ending in one tested commit. Split anything bigger
  into numbered subtasks (12.3 -> 12.3.1, 12.3.2, ...), each buildable and testable alone.
  Also split a plan longer than about 200 lines or one expected to change more than about
  1,500 lines of code.

## 3. Write the plan

Replace the **Plan** section of the task file with: Goal, Approach, Steps, Files affected, Tests, Docs to update, Out of scope, Model. **Model** is the model recommended for `/dev`, on its own line as one of `opus`, `sonnet` or `haiku`, with a short reason (e.g. Haiku for a mechanical change, Sonnet for typical work, Opus for a tricky design or a large refactor). Add the important decisions, with the date, to **Decisions**. If the task was blocked and is now unblocked, clear **Blocked**.

The plan must be detailed enough for `/dev` to implement it unattended, without asking questions.

- Write tests from the use cases / business rules I give. Look actively for corner cases;
  when the right behavior isn't clear, ask me.
- If I don't have an answer yet, don't block: pick a reasonable provisional behavior and
  record it as an open question.

Unresolved decisions go in `.claude/OPEN_QUESTIONS.md`: the question, the provisional
  choice, and where it lives in the code/tests. Remove entries once I decide.

## 4. Update the task

- In `TASKS.md`, set the task to `[p]`.
- Commit to `master` with the message `<id>: Plan <title>` and push to GitHub.

This skill is authorized to edit tasks as well. (see: /task and /bug)
