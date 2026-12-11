---
name: "source-command-pr-review"
description: "Review an existing GitHub PR by number, URL, or current branch"
---

# source-command-pr-review

Use this skill when the user asks to run the migrated source command `pr-review`.

## Command Template

<!-- Generated from ~/.agents/workflows/pr-review.md. Do not edit this copy directly. -->

Apply the `reviewing-prs` skill for the underlying workflow.

## Instructions

Apply the `reviewing-prs` skill in this main conversation. Treat a user-supplied argument as the PR number or URL. If no argument is supplied, resolve the PR from the current branch as directed by the skill.

Do not launch a `pr-review` agent. The main conversation must directly launch any specialized reviewer Tasks so the task hierarchy never exceeds two layers.
