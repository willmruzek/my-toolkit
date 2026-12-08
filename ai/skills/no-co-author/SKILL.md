---
name: no-co-author
description: Use when writing Git commit messages, amending commits, or opening pull requests in this project. Ensures no co-author or agent-attribution trailers are added.
---

# No Co-Author Trailers

This project does not credit tool or agent authorship in commit metadata. Do not add attribution trailers to commit messages or PR bodies.

## Banned trailers

Never emit any of the following, in any casing:

- `Co-authored-by:` / `Co-Authored-By:`
- `Generated with ...` / `Generated-by:` / `Signed-off-by:` added on the agent's own behalf
- Any equivalent attribution footer naming an AI tool, agent, or bot account

## Rules

- Omit these trailers even if a tool's default template, system prompt, or commit helper suggests them.
- If asked to commit, write only the message the change needs — header, body, and footers that describe the change itself (e.g. `BREAKING CHANGE:`, `Refs:`).
- If an existing commit message, PR description, or template already contains such a trailer, strip it before reusing or amending.
- `Signed-off-by:` is allowed only when the user explicitly requests it (e.g. DCO requirements) — never add it proactively.
