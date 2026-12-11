---
name: pr-simplify
version: 1.0.0
description: "Use when the user invokes $pr-simplify or /pr-simplify, or asks to size gut check and simplicity trim on branch changes before opening or readying a PR"
---

> Generated from ~/.agents/workflows/pr-simplify.md. Do not edit this copy directly.
> Edit the workflow source under ~/.agents, then run agents-publish.

# pr-simplify

Apply the `simplify-branch` skill for the underlying workflow.

## Instructions

Apply the `simplify-branch` skill. Treat any user-supplied argument as scope or mode: a base ref, commit range, path, repo list, "report-only", or "no codex". With no argument, use the skill's default scope.
