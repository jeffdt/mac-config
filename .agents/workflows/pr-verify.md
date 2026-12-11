---
name: pr-verify
description: "Vet the branch diff against the ticket's problem statement, definition of done and acceptance criteria before opening or readying a PR"
skill: verify-against-ticket
claude_command: pr/verify
claude_allowed_tools: "Bash, Read, Grep, Glob, Agent, AskUserQuestion, Skill, mcp__claude_ai_Linear__get_issue, mcp__claude_ai_Linear__list_comments, mcp__claude_ai_Linear__get_project, mcp__claude_ai_Linear__extract_images"
---

## Instructions

Apply the `verify-against-ticket` skill. Treat any user-supplied argument as the ticket ID or URL, a base ref, or a plan or spec path. With no argument, resolve the ticket from the branch as the skill directs.
