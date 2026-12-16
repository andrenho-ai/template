---
name: docs
description: Review and reorganize the user documentation in doc/ (user guide, internals, interfaces), checking it against the code.
disable-model-invocation: true
---

# /docs - review the user documentation

## Track and model

- **Track:** DOC.
- **Model:** Opus or Sonnet. If this session runs another model, say so in one line and suggest `/model sonnet`; don't block.

`doc/` is written by Claude for the user, and is also Claude's main reference on how the software works. `.claude/modules/` only complements it.

1. Read all of `doc/` and compare it with the current code.
2. Check that it is organized into:
   - `doc/user/` - how to use the software as an end user.
   - `doc/internals/` - how the software works inside.
   - `doc/interface/` - APIs, file formats, protocols and other interfaces.
   - `doc/README.md` - index of all pages.
3. Fix what is wrong:
   - Outdated or incorrect information.
   - Missing features, modules or interfaces.
   - Duplicated content (keep it in one place and link to it).
   - Pages that are too long (split) or too thin (merge).
   - Broken links.
4. If `.claude/modules/` repeats something that is now covered in `doc/`, remove it from there. If it has something that belongs in `doc/`, move it.
5. Commit to `master` with the message `Docs: <short summary>` and push to GitHub. Summarize the changes to the user.
