---
name: handoff
description: End-of-session handoff - update STATUS.md and other pending documentation, archive old Done tasks and stale information, commit and push.
disable-model-invocation: true
---

# /handoff - end of session

## Track and model

- **Track:** DOC.
- **Model:** Sonnet. If this session runs another model, say so in one line and suggest `/model sonnet`; don't block.

Meant for the end of a large session, so the next session (with a fresh context) can pick up where this one left off.

1. **Status:** update `.claude/STATUS.md`: what's done and what's next, plus decisions in progress, blockers and context worth knowing.
2. **Pending docs:** make sure everything done in the session is reflected in `doc/` (the main reference), `.claude/modules/` (only gotchas, invariants, and what is missing from `doc/`) and the task files (**Decisions**, **Blocked**).
3. **Archive Done tasks:** keep the 10 most recent entries in the **Done** section of `TASKS.md`. Move the older ones to `.claude/archive/TASKS_DONE.md` (appending, keeping their IDs), move their task files to `.claude/archive/tasks/`, and update their links to the new location. IDs stay reserved forever (see `/task`).
4. **Open questions:** remove entries from `.claude/OPEN_QUESTIONS.md` that were decided in the session.
5. **Archive stale info:** move content no longer needed for daily work (outdated notes in `.claude/modules/`, old sections of `STATUS.md`) to files in `.claude/archive/`.
6. **Commit:** if anything changed, commit to `master` with the message `Handoff: <short summary>` and push to GitHub. If nothing changed, say so and skip the commit.
