---
description: Clean up stale worktrees across repos and triage the ones the daily job flagged as aging
allowed-tools: Bash(wt *), Bash(git *), Bash(gh pr list*), Bash(gh pr view*), Bash(mkdir *), Bash(date *), Bash(cat *), Bash(ls *), AskUserQuestion
---

## Pre-computed Context

- Current directory: !`pwd`
- Is git repo: !`git rev-parse --is-inside-work-tree 2>/dev/null && echo "yes" || echo "no"`
- Repo toplevel (if in repo): !`git rev-parse --show-toplevel 2>/dev/null || echo ""`
- Latest aging report from the daily job: !`cat ~/.local/share/wt-prune/aging.md 2>/dev/null || echo "(none yet)"`

## Configuration

Multi-repo mode covers every main checkout directly under `~/r`: directories that contain a `.git` **directory**. wt's sibling worktrees (e.g. `~/r/my-repo.jeffdt-foo`) have a `.git` file and are not repos to scan.

Audit log: `~/.local/share/wt-prune/history.log`. The unattended weekday job (`~/.agents/scripts/wt-prune-daily.sh`, LaunchAgent `com.jeff.wt-prune-daily`) applies Phase 1 on its own and writes the aging report above; this command is the interactive follow-up.

## Scope Detection

- Current directory is `~/r` exactly: process every main checkout under `~/r`
- Inside a git repo: process only that repo
- Otherwise: tell the user to run from a repo or from `~/r`

## Reading `wt list`

Run `wt list --format json -C <repo_path>` and use `.items[]`. Relevant fields:
- `.worktree.main`: true for the main checkout; always skip it
- `.worktree.path`: skip entries whose basename ends with `.pr-review` (the legacy unnumbered review slot). Per-PR slots `*.pr-review-<digits>` are NOT skipped.
- `.branch`: null for detached HEAD (use the path to remove)
- `.worktree.changes`: dirty if any of `staged`, `modified`, `untracked`, `renamed`, `deleted`, `conflicted` is true
- `.upstream`: null when the branch was never pushed
- `.display.state`: `integrated` means merged into the local default branch
- `.head.committed_at`: ISO timestamp of the last commit; age = now minus this

Get a branch's PR state once and reuse it: `gh pr list --repo <org/repo> --head <branch> --state all --limit 1 --json state,number,url`. Derive `<org/repo>` from `git -C <repo_path> remote get-url origin` (strip `git@github.com:` / `https://github.com/` and `.git`). The local default branch drifts behind origin, so a merged PR counts as merged even when `display.state` says otherwise.

## Phase 1: Safe Removals (automatic)

Only delete a branch when it is merged. Every other removal keeps the local branch. Never pass `-f`, so wt refuses a worktree with uncommitted changes. Removing a clean worktree loses nothing.

Keep, as if dirty, any worktree with files in `plans/` or `specs/` (gitignored, so `wt` doesn't count them as changes). A branch whose reflog has a single entry (`git -C <repo> reflog show refs/heads/<branch> | wc -l` is 1) has never been committed to; `wt` calls it `integrated`, but it isn't merged, so don't treat it as merged. For the orphan rule, measure age from the newer of the last commit and the last reflog entry (`git -C <repo> log -g -1 --format=%ct refs/heads/<branch>`), so a branch created today from an old commit isn't an orphan.

For each clean worktree with a branch:

| Condition | Command | Log reason |
|---|---|---|
| `display.state == "integrated"` or PR `MERGED` | `wt remove -y --foreground -D -C <repo> <branch>` | `merged` / `PR #N merged` |
| PR `CLOSED` | `wt remove -y --foreground --no-delete-branch -C <repo> <branch>` | `PR #N closed` |
| no upstream and last commit older than 7 days | `wt remove -y --foreground --no-delete-branch -C <repo> <branch>` | `orphan <N>d` |

Log each: `echo "<ISO timestamp> MANUAL <repo_name> <branch> removed (<reason>)" >> ~/.local/share/wt-prune/history.log`

Report what was removed per repo before Phase 2.

## Phase 2: Stuck Worktrees (interactive)

Candidates: everything not removed in Phase 1 whose last commit is older than 7 days, including dirty worktrees, open-PR worktrees, pushed-but-no-PR branches and detached HEADs. Start with anything listed in the aging report above.

For each, show branch, age, dirty/clean (and for dirty ones, `git -C <path> status --short` so the user can see what would be lost), upstream ahead count, and PR state/URL. Then ask what to do:
- **Remove, keep branch**: `wt remove -y --foreground --no-delete-branch -C <repo> <branch>`. Only offered for clean worktrees.
- **Remove and delete branch**: `wt remove -y --foreground -D -C <repo> <branch>`, adding `-f` only when the user explicitly confirms discarding uncommitted changes.
- **Keep**

Detached HEAD worktrees: remove with `git -C <repo> worktree remove <path>` (add `--force` only on explicit confirmation).

Log each removal with reason `user confirmed`.

## Phase 3: Summary

Print one line per repo with merged / closed / orphan / user-removed / kept counts, skipping repos with nothing to report.

Always `mkdir -p ~/.local/share/wt-prune` before writing the log.
