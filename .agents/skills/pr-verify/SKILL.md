---
name: pr-verify
version: 1.0.0
description: "Use when the user invokes $pr-verify or /pr-verify, or asks to vet the branch diff against the ticket's problem statement, definition of done and acceptance criteria before opening or readying a PR"
---

> Generated from ~/.agents/workflows/pr-verify.md. Do not edit this copy directly.
> Edit the workflow source under ~/.agents, then run agents-publish.

# pr-verify

Apply the `verify-against-ticket` skill for the underlying workflow.

## Instructions

Apply the `verify-against-ticket` skill. Treat any user-supplied argument as the ticket ID or URL, a base ref, or a plan or spec path. With no argument, resolve the ticket from the branch as the skill directs.
