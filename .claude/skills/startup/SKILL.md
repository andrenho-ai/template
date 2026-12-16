---
name: startup
description: First-time setup of a project created from this template. Interviews the user and fills in CLAUDE.md, WORKING_AGREEMENT.md, STATUS.md, TASKS.md and doc/.
disable-model-invocation: true
---

# /startup - first-time project setup

Run once, right after creating a project from the template. Interactive: it cannot run unattended.

## 1. Check the state

- If `CLAUDE.md` no longer contains `{{` placeholders, the project was already set up. Tell the user and ask whether to re-run setup anyway.

## 2. Interview the user

Ask, a few questions at a time (use AskUserQuestion where there are clear options):

1. Project name and a one-paragraph description: what it is, who it is for.
2. Language, framework and main libraries.
3. Commands to build, run, run the full test suite, and run the tests of a single module/file. Offer to propose them if the project is new.
4. Working agreement: design, implementation, testing, documentation and communication principles. Offer the placeholders in `.claude/WORKING_AGREEMENT.md` as starting suggestions.
5. Initial blocks (superfeatures) and tasks, if the user already has them in mind.
6. Whether to replace this template's `README.md` with a project README (keeping the workflow section, or moving it to `doc/`).

## 3. Fill in the files

- `CLAUDE.md`: replace every `{{...}}` placeholder.
- `.claude/WORKING_AGREEMENT.md`: write the agreed principles; remove the placeholders.
- `.claude/STATUS.md`: date, and "Project just set up" as the current state.
- `TASKS.md`: add the initial blocks and tasks following the `/task` rules (immutable IDs starting at `1`, `99` reserved for bugs, a task file for each task, status `[ ]`). Remove the example comments only if the user wants.
- `doc/`: add an initial page to `user/`, `internals/` and `interface/` if there is anything to say yet, and list them in `doc/README.md`.
- `README.md`: as decided in step 2.

Do not create `.claude/NEXT.txt`: it is the user's file.

## 4. Scaffold (only if the user asks)

If the project is new, offer to create the minimal project skeleton (build files, a hello-world, one passing test) so `/test` works from day one. Run the build and test commands to confirm they work.

## 5. Commit

Commit everything to `master` with the message `Set up project from template`, and push to GitHub.
