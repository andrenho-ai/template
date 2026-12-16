# New AI project template 

Template for new AI projects.

Use the skill `/startup` to setup this project for the first time. It'll go through the information that is required.

## Workflow

All pending tasks are stored in [TASKS.md](TASKS.md). It's organized in blocks (superfeatures), and tasks can be divided in subtasks (and subsubtasks, etc). The task can be in one of three blocks in this file: pending, far future, and done. They are moved to "Done" automatically when completed.

Workflow is `CREATE TASK -> ANALYZE -> DEVELOP -> FULL TEST`. Each feature go through these tracks:

`/task` skill is used to manage and add new tasks to the [TASKS.md](TASKS.md) file. `/bug` is similar but automatically but the task under "Bugs".

`/analyze [task]` skill is used to plan the task. Once the discussion/interview is completed, a plan file is created under `.claude/plans/`, and a link to the plan is added in the TASKS file.

`/dev [tasks...]` skill is used to implement the tasks, based on the plan. After development, tests related to the task are executed, and fixed if necessary. After that, the user docs in `/docs` are updated based on latest development.

`/test` will run a full test battery. Failures are registered in [.claude/FAILURES.md](.claude/FAILURES.md), and can be fixed with a `/dev` session.

`/handoff` will update any pending documentation -- it's supposed to be used at the end of large session. It'll also move things no longer relevant to archive files.

`/docs` will automatically review and organize user documentation in `doc/`.

## Unattended work

`./unattended.sh` can be used for running unattended work. It will run the file `.claude/NEXT.txt` and execute all tasks described in this document. 

It contain one task per line, it could be a task number, a task description, or a command such as `/test` or `/handoff`. It'll clear the context between each task. It will ignore comments starting with `#`, and if finds `stop` will not continue after that. As soon as a task is concluded, it is removed from this file. It'll read the file again before every task, so the file can be edited while a task is running.

## Files

All claude-related files are in `.claude/`, except for `CLAUDE.md` and `TASKS.md`. These files are usually meant for Claude and not for user edition.

* `CLAUDE.md` - entry point for Claude
* `.claude/archive/` - archived information no longer used by Claude on daily tasks
* `.claude/FAILURE.md` - failed tests in the last run
* `.claude/STATUS.md` - keeps track of "Where we are" and "what we should do next"
* `.claude/TASK_NOTES.md` - `TASKS.md` contains a brief task description, any additional detail goes into this file
* `.claude/UNATTENDED_QUEUE.md` - describes to the user how to manage and run the unattended queue
* `.claude/WORKING_AGREEMENT.md` - principles on how to design and implement the work, should be read by CLAUDE.md
* `.claude/modules/` - a description of each one of the modules for benefit of Claude
* `.claude/plans/` - plans for upcoming work, created on an `/analyze` section
* `.claude/skills/` - skills, described above

Claude can create other files not in this list in `.claude` directory.

The directory `doc/` contain Claude-generated documentation for the user benefit: description of (1) how to use the software for the final user, (2) internals, and (3) interface documentation. This documentation can and should be used by Claude itself to understand how the software works.
