---
name: test
description: Run the full test battery and record failures in .claude/FAILURE.md.
disable-model-invocation: true
---

# /test - full test battery

## Track and model

- **Track:** TEST.
- **Model:** Haiku. If this session runs another model, say so in one line and suggest `/model haiku`; don't block.

1. Run the full test suite with the command in `CLAUDE.md` (and any other checks it lists: build, lint, type check).
2. Overwrite `.claude/FAILURE.md`, following the format commented in that file:
   - Header with the date and time, the command run, and the counts (passed / failed / skipped).
   - One section per failure: test name, the error (short), likely cause with `file:line` if it can be found quickly, and the related task ID if there is one.
   - If everything passed, write "No failures recorded."
3. Do **not** fix anything: failures are fixed in a `/dev` session (`/dev failures`, or `failures` as a line in `.claude/NEXT.txt`). Do not create tasks or bugs for them unless the user asks.
4. Commit `.claude/FAILURE.md` to `master` with the message `Test run: <n> failures` and push to GitHub.
5. Notify me: run `scripts/notify-slack.sh "*Tests* <passed> passed, <failed> failed<, and the names of the failing tests, if any>"`.
6. Report the summary to the user.

Take `.claude/TEST.lock` before running (write the date in it) and delete it at the end. If someone else holds it, wait up to 30 minutes, checking every few minutes, then stop and say so.
