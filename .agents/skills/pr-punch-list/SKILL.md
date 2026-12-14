---
name: pr-punch-list
version: 1.2.0
description: "Use when the user asks, in a ticket implementation session, where its work stands: 'status', 'where are we on these PRs', 'what needs me', 'punch list', 'catch me up', after time away, or /project:status. Finds the session's own PRs in flight (including stacks), reports each one's state in a table that shows how they stack, and ranks what needs the user's attention. A feature orchestrator uses it for its roll-up across tickets. Read-only; doesn't fix anything (use /pr:hospital for that)."
---

# PR punch list

Report a set of PRs as a punch list: every PR in flight, what state each is in, and what needs the user most right now. The user runs this in one of several ticket sessions to get back up to speed fast, so it has to be quick to read. Read-only; change nothing.

If this session is a feature coordinator (running the `feature-orchestrator` skill), follow its **Roll-up** section instead: it gathers every ticket's PRs, then uses the checks and output below.

Read `~/.agents/local/references/pr-punch-list.md` when it exists: it has the employer's sources (review channel, e2e status, release gate).

## Find the PRs

Without being told: the current branch's PR, PRs this session opened or discussed, branches stacked on or under them, and the PRs in the session's plan (`./plans/`). Include merged PRs only when something is still pending on them (release, validation). If you can't find any, ask.

For each PR, note its base: a PR whose base is another PR's branch is stacked on it.

## Check each PR

| Check | How |
|-------|-----|
| Stage | `gh pr view <n> --json state,isDraft,baseRefName,headRefOid,reviewRequests,latestReviews,reviewDecision`: draft, ready, in review, approved, merged |
| Pushed | Local branch vs `origin/<branch>`: unpushed commits or a dirty tree |
| CI | `gh pr checks <n>`: failures by name |
| Main | `git fetch origin main`, then `git merge-tree --write-tree --name-only origin/main origin/<branch>`: conflicting files, and how far behind. Don't trust `mergeable`; it often says UNKNOWN |
| Threads | `pull_request_read` `get_review_comments` (GitHub MCP; `gh api` is denied). Count unresolved bot and reviewer threads; leave out the author's own deliberately open threads (for example one holding the merge), but mention them |
| e2e | The head SHA the run tested. If the head moved since, say whether the new commits are only a main merge or rebase |
| Review | Who's requested and how: auto-requested (CODEOWNERS on leaving draft) vs tagged by the user. A reviewer saying they've started counts as in progress |
| After merge | The employer's release and validation gate |

Run Slack searches in a subagent (Haiku is enough).

## Output

A table with one row per PR. The PR column draws the stack: the base first, each PR stacked on it below with `└`. Mark cells ✅ done, 🟡 partly or stale, ❌ failing or blocked, ⬜ not started, with a few words where a mark needs it (a SHA, a file, who). The last column says what's blocking that PR.

```
| PR | Stage | CI | e2e | Main | Blocking |
|----|-------|----|-----|------|----------|
| #12192 | ready | ✅ | 🟡 c6f56be, head moved (main merge) | ❌ ApplicationFlowConfig.kt | the conflict |
| └ #12230 | ready | ✅ | ⬜ | ✅ | 1 bot thread; Travis reviewing |
```

Then **Needs you now**: at most three items, ranked by how much they unblock (a fix on a base PR unblocks everything stacked on it), then by age. Each says what to do and which PR. Leave out things that are waiting on someone else unless the wait is long enough to nudge them.

Keep it to the table and the list. Don't narrate how each cell was checked unless asked.
