---
name: startup
description: First-time setup of a project created from this template. Interviews the user and fills in CLAUDE.md, STATUS.md, TASKS.md and doc/.
disable-model-invocation: true
---

# /startup - first-time project setup

## Track and model

- **Track:** STARTUP.
- **Model:** Opus or above. If this session runs another model, say so in one line and suggest `/model opus`; don't block.

Run once, right after creating a project from the template. Interactive: it cannot run unattended.

## 1. Check the state

- If `CLAUDE.md` no longer contains `{{` placeholders, the project was already set up. Tell the user and ask whether to re-run setup anyway.

## 2. Interview the user

Ask one question at a time, each with a short background; group small related questions (use AskUserQuestion where there are clear options):

1. Project name and a one-paragraph description: what it is, who it is for.
2. Language, framework and main libraries.
3. Commands to build, run, run the full test suite, and run the tests of a single module/file. Offer to propose them if the project is new.
4. Project-specific rules that are not in `.claude/WORKING_AGREEMENT.md` (e.g. coding conventions of the stack). The working agreement itself is the user's and is the same for every project: never change it here.
5. Whether Slack notifications are set up (`SLACK_WEBHOOK_URL` in the environment, or the URL in `.claude/slack-webhook`, used by `scripts/notify-slack.sh`; test it with `scripts/notify-slack.sh "test"`), and whether tmux is installed (needed by `./unattended.sh`).
6. Initial blocks (superfeatures) and tasks, if the user already has them in mind.
7. Whether to replace this template's `README.md` with a project README (keeping the workflow section, or moving it to `doc/`).

## 3. Fill in the files

- `CLAUDE.md`: replace every `{{...}}` placeholder, and add the project-specific rules (if any) under **Rules**.
- `.claude/STATUS.md`: the date, "Project set up" under **Done recently**, and the first tasks under **Next**.
- `TASKS.md`: add the initial blocks and tasks following the `/task` rules (immutable IDs starting at `1`, `99` reserved for bugs, a task file for each task, status `[ ]`). Remove the example comments only if the user wants.
- `doc/`: add an initial page to `user/`, `internals/` and `interface/` if there is anything to say yet, and list them in `doc/README.md`.
- `README.md`: as decided in step 2.

Do not change `.claude/WORKING_AGREEMENT.md`.

Do not create `.claude/NEXT.txt`: it is the user's file.

## 4. Scaffold (only if the user asks)

If the project is new, offer to create the minimal project skeleton (build files, a hello-world, one passing test) so `/test` works from day one. Run the build and test commands to confirm they work.

## 5. Commit

Commit everything to `master` with the message `Set up project from template`, and push to GitHub.
