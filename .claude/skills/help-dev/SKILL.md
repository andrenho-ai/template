---
name: help-dev
description: List all the project's skills (slash commands) with their track, recommended model and a short description of what each does.
---

# /help-dev - list the skills

## Track and model

- **Track:** none (read-only).
- **Model:** any; Haiku is enough.

Read every `.claude/skills/*/SKILL.md` (the `description` in the front matter, and the **Track** and **Model** lines) and show one table, in workflow order (`/startup`, `/task`, `/bug`, `/analyze`, `/dev`, `/test`, `/handoff`, `/docs`, then any others alphabetically):

| Skill | Track | Model | What it does |
|---|---|---|---|

Keep each description to one short line. Below the table, add one line with the workflow: `/task -> /analyze -> /dev -> /test`, and one line saying that `./unattended.sh` runs the queue in `.claude/NEXT.txt` (see `README.md`).

Do not change any file.
