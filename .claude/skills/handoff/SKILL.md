---
name: handoff
description: End-of-session handoff - update STATUS.md and other pending documentation, archive old Done tasks and stale information, commit and push.
disable-model-invocation: true
---

# /handoff - end of session

Meant for the end of a large session, so the next session (with a fresh context) can pick up where this one left off.

1. **Status:** update `.claude/STATUS.md` (date, where we are, decisions in progress, blockers, context worth knowing). Do not list next tasks there.
2. **Pending docs:** make sure everything done in the session is reflected in `doc/`, `.claude/modules/` and the task files (**Decisions**, **Blocked**).
3. **Archive Done tasks:** move Done entries from `TASKS.md` to `.claude/archive/TASKS_DONE.md` (appending, keeping IDs and dates), and their task files to `.claude/archive/tasks/`. Keep the {{N, e.g. 10}} most recent Done entries in `TASKS.md`.
4. **Archive stale info:** move content no longer needed for daily work (outdated notes in `.claude/modules/`, old sections of `STATUS.md`) to files in `.claude/archive/`.
5. **Commit:** if anything changed, commit to `master` with the message `Handoff: <short summary>` and push to GitHub. If nothing changed, say so and skip the commit.
