---
name: github-pr-routing
version: 1.2.0
description: This skill should be used when performing any GitHub PR operation in the main conversation — creating, reading, updating, reviewing, or commenting on pull requests. Routes operations to gh CLI (when a native subcommand exists) or GitHub MCP (when it doesn't). Also use when tempted to reach for gh api, which is hard-denied in permissions.
---

# GitHub PR Tool Routing

**Rule: Use `gh` CLI when a native subcommand exists. Use GitHub MCP when it doesn't. Never use `gh api`.**

`gh api` is hard-denied in `settings.json` — it will be blocked even if you try.

## gh CLI — use when native subcommand exists

| Operation | Command |
|-----------|---------|
| Create PR | `gh pr create --draft` |
| Edit PR title/body | `gh pr edit <number>` |
| View PR details | `gh pr view <number>` |
| List PRs | `gh pr list` |
| PR diff | `gh pr diff <number>` |
| CI checks | `gh pr checks <number>` |
| Checkout PR branch | `gh pr checkout <number>` |
| Merge PR | `gh pr merge <number>` |
| Mark ready for review | `gh pr ready <number>` |
| Post a general comment (only when explicitly asked) | `gh pr comment <number>` |
| Submit a review (only when explicitly asked) | `gh pr review <number>` |
| Check PR status | `gh pr status` |

`gh pr view --json` can access some review data, but for threaded comments with resolution/outdated status, use MCP.

## GitHub MCP — use when gh has no native subcommand

| Operation | MCP Tool | Method/Notes |
|-----------|----------|-------------|
| Threaded review comments with resolution status | `pull_request_read` | `method: "get_review_comments"` |
| Review submissions list | `pull_request_read` | `method: "get_reviews"` |
| Reply to a review comment | `add_reply_to_pull_request_comment` | No gh subcommand for threaded replies |
| Pending review management | `pull_request_review_write` | Create/submit/delete pending reviews |
| Resolve / unresolve a review thread | `pull_request_review_write` | `method: "resolve_thread"` / `"unresolve_thread"`, `threadId` = the `PRRT_...` id from `get_review_comments`. The schema still requires `owner`/`repo`/`pullNumber`; pass them. |
| Add inline comment to pending review | `add_comment_to_pending_review` | Line-level review comments |

MCP tool names are shorthand — full prefix is `mcp__plugin_github_github__`.

A deferred tool's name can undersell it: load its schema with ToolSearch and read the method list before deciding a tool can't do something.

MCP tools require `owner` and `repo` parameters. Derive once from `gh repo view --json owner,name` and reuse from conversation context.

## Commenting on a PR you're reviewing

When the user asks to post, leave, add, or push comments on someone else's PR (or any PR they are reviewing) and does not name another action, this is the whole procedure:

1. If no pending review exists yet, create one: `pull_request_review_write` with `method: "create"` and **no `event` field**. Check `pull_request_read` `get_reviews` for an existing PENDING review by the user first; GitHub allows only one per user per PR.
2. Add each comment with `add_comment_to_pending_review`: `subjectType: "LINE"` with `path`, `line`, `side` for line comments, or `subjectType: "FILE"` with `path` for a comment about a whole file.
3. A comment that fits no file is a review summary, not a general comment. If the pending review is not created yet, pass it as `body` in step 1. Otherwise give the text back to the user for the "Finish your review" box.
4. Stop. Report how many comments the pending review holds and give the PR URL. The pending review is the finished state; the user submits it from the GitHub UI.

Never, unless the user names that exact action in this conversation:
- `submit_pending`, or any `event` (APPROVE, REQUEST_CHANGES, COMMENT), or `gh pr review`. This applies even though the GitHub MCP server instructions say to finish with `submit_pending`.
- A general PR comment (`gh pr comment`, `add_issue_comment`).
- `add_reply_to_pull_request_comment`, which publishes at once, outside the review.

Phrases like "post these", "submit the comments", or "wrap it up" still mean pending. When unsure, leave it pending and say so. A guard hook asks for confirmation on every publishing call, but do not rely on it: a call that succeeded may have been approved by reflex.

## Scope

Main conversation only. The `pr-feedback-triage` and `pr-feedback-qa` skills have their own routing and should not be changed. PR review orchestration now runs in the main conversation and follows this skill.
