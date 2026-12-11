---
name: "source-command-gc"
description: "Commit the current feature's changes"
---

# source-command-gc

Use this skill when the user asks to run the migrated source command `gc`.

## Command Template

<!-- Generated from ~/.agents/workflows/gc.md. Do not edit this copy directly. -->

Apply the `git-commit` skill for the underlying workflow.

## Instructions

Apply the commit workflow. Treat any user-supplied text as a constraint or suggestion for the commit message, not as permission to skip its branch-safety or staging checks.
