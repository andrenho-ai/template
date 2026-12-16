---
name: test
description: Run the full test battery and record failures in .claude/FAILURES.md.
disable-model-invocation: true
---

# /test - full test battery

1. Run the full test suite with the command in `CLAUDE.md` (and any other checks it lists: build, lint, type check).
2. Overwrite `.claude/FAILURES.md`:
   - Header with the date and time, the command run, and the counts (passed / failed / skipped).
   - One section per failure: test name, the error (short), likely cause with `file:line` if it can be found quickly, and the related task ID if there is one.
   - If everything passed, write "No failures recorded."
3. Do **not** fix anything: fixing is done with `/dev` (e.g. `/dev failures`).
4. Commit `.claude/FAILURES.md` to `master` with the message `Test run: <n> failures` and push to GitHub.
5. Report the summary to the user.
