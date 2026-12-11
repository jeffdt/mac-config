---
name: "source-command-gcp"
description: "Commit and push the current feature's changes"
---

# source-command-gcp

Use this skill when the user asks to run the migrated source command `gcp`.

## Command Template

<!-- Generated from ~/.agents/workflows/gcp.md. Do not edit this copy directly. -->

Apply the `git-push` skill for the underlying workflow.

## Instructions

First apply the `git-commit` skill. After a successful commit, apply the `git-push` skill. Do not push when the commit workflow cannot safely complete.
