# New AI project template 

Template for new AI projects.

Use the skill `/startup` to setup this project for the first time. It'll go through the information that is required.

## Workflow

All pending tasks are stored in [TASKS.md](TASKS.md). It's organized in blocks (superfeatures), and tasks can be divided in subtasks (and subsubtasks, etc). The task can be in one of three blocks in this file: pending, far future, and done. They are moved to "Done" automatically when completed.

Workflow is `CREATE TASK -> ANALYZE -> DEVELOP -> FULL TEST`. Each feature go through these tracks:

`/task` skill is used to manage and add new tasks to the [TASKS.md](TASKS.md) file.

`/analyze [task]` skill is used to plan the task. Once the discussion/interview is completed, a plan file is created under `.claude/plans/`, and a link to the plan is added in the TASKS file.

`/dev [tasks...]` skill is used to implement the tasks, based on the plan. After development, tests related to the task are executed, and fixed if necessary.

`/test` will run a full test battery. Failures are registered in [.claude/FAILURES.md](.claude/FAILURES.md), and can be fixed with a `/dev` session.

`/handoff` will update any pending documentation -- it's supposed to be used at the end of large session.

## Unattended work



## Files
