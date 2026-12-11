---
name: "source-command-pr-draft"
description: "Create a draft pull request for the current branch"
---

# source-command-pr-draft

Use this skill when the user asks to run the migrated source command `pr-draft`.

## Command Template

<!-- Generated from ~/.agents/workflows/pr-draft.md. Do not edit this copy directly. -->

Apply the `create-pr` skill for the underlying workflow.

## Instructions

Apply the `create-pr` skill. Treat a user-supplied argument as the ticket identifier when one is supplied; otherwise let the underlying workflow detect the ticket.
