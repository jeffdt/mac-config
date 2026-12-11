---
name: pr-simplify
description: "Size gut check and simplicity trim on branch changes before opening or readying a PR"
skill: simplify-branch
claude_command: pr/simplify
claude_allowed_tools: "Bash, Read, Grep, Glob, Edit, Agent, AskUserQuestion, Skill"
---

## Instructions

Apply the `simplify-branch` skill. Treat any user-supplied argument as scope or mode: a base ref, commit range, path, repo list, "report-only", or "no codex". With no argument, use the skill's default scope.
