---
name: simplify-branch
version: 1.0.0
description: "Use before opening, readying, or pushing a PR, and after finishing implementation of a ticket or plan, to gut-check the size of a branch diff and trim it for simplicity. Also use when the user says simplify, trim, tighten, shrink, 'is this too big', 'any cuts', 'make this smaller', 'cleanup pass', or 'simplification pass', or invokes /pr:simplify. Works on any repo, any base (main, a stacked parent branch, a commit range, or a path), one repo or several. Not a bug hunt; use a review skill for correctness."
---

## Scope: decide what to simplify

Resolve the target in this order and state it in one line before starting (`<repo>: <base>...HEAD, N commits`):

1. **User-given scope wins.** An argument may be a base ref (`origin/feature/x`), a commit or range (`a1d46d0..HEAD`), a path filter, or "this repo" / "both repos". Use it verbatim.
2. **Stacked or shared branches.** If the branch contains commits that aren't the user's (`git log --format='%h %an %s' <base>..HEAD`, or an open PR whose base isn't the default branch), the base is the parent branch or the last commit by someone else, never the default branch. Never trim code outside the lines this work changed. If it's ambiguous, ask once.
3. **Default.** The remote default branch (`git symbolic-ref refs/remotes/origin/HEAD`, falling back to `main`, then `master`) three-dot diffed against HEAD.
4. **Uncommitted work.** If the tree is dirty and there are no branch commits, scope to the working-tree diff instead of stopping.

Stop only if there's nothing to simplify (empty diff) or HEAD is the default branch with no uncommitted changes.

**Several repos:** run the whole flow per repo, one repo at a time, with its own scope line, tests, and commit. Summarize all repos together at the end.

## Modes

- **apply (default):** make the cuts and commit.
- **report-only:** if the user says "just list", "dry run", "what would you cut", or the branch is already pushed with an open PR and they didn't ask for changes, stop after the merged list and don't edit.
- **no codex:** skip the Codex reviewer if the user asks, or the codex plugin is unavailable; say so in the report.

## 1. Gut check the size

Find what the change is supposed to be, in order: the open PR title and body (`gh pr view` if one exists), the plan in `./plans/` (use its "Size" estimate if present), the ticket, then commit messages.

Split the diff stat into production and test lines. Answer in two or three sentences: would a reader of the title expect a diff this big, and if a plan estimate exists, how far over it is and which files account for it. Don't propose splitting the PR here. If it's still surprising after the trim, say so at the end and offer one sentence for the PR description explaining why.

## 2. Independent simplicity reviews

Dispatch two read-only reviewers in parallel in one message:

- `Agent` with `subagent_type: general-purpose` that invokes the `ponytail:ponytail-review` skill.
- `Agent` with `subagent_type: codex:codex-rescue` (one at a time across repos; parallel Codex runs get killed. If it dies with exit 137, see the `codex-review` skill).

For a very small diff (under about 40 changed lines), a single reviewer is enough; skip Codex.

Give both the same self-contained brief:

- Worktree path, scope line, and the exact diff command.
- Two or three sentences on what the change does, plus the line counts from step 1.
- Properties that must survive: security checks, data-loss handling, validation at trust boundaries, anything the plan or PR calls a requirement. Simpler implementations are welcome; removal isn't.
- If the scope excludes someone else's code, say which lines are off limits. A cut that reshapes their code is only worth proposing if it makes this diff smaller to rebase.
- What to hunt: methods or queries that collapse into one; error or refusal branches whose distinct messages don't change what the caller can do; helpers that duplicate something already in the codebase (grep for it); wrapper try/catch or null handling the callee already covers; hand-written utilities the repo or stdlib provides; docs or README lines that repeat the code docs; the same behavior tested at more than one layer; test files that could fold into existing ones; test setup that duplicates existing fixtures; tests that could be parametrized.
- Read-only: no edits, commits, or pushes.
- Return a ranked list, biggest savings first: `file:line`, the change, estimated lines saved (production and tests separately), risk.

## 3. Merge and apply

Merge the two lists:

- **Both found it:** apply.
- **Only one found it:** apply if it's low risk and removes code rather than rewriting it; otherwise hold it.
- Keep one regression test close to the code for any security or atomicity property, even when a higher-layer test covers it.

Show held items in one short list (what, lines saved, why held) and ask with AskUserQuestion which to apply. Skip the question if nothing was held.

Apply the cuts. Run the repo's own tests and linter (find them in its README, Makefile, build files, or CLAUDE.md; run only the affected modules when the repo is big). Fix breakage, then commit once with the `git-commit` skill as a new commit; never rewrite history. If the user's workflow requires approval before commits, show the diff and message and wait.

Report: before and after line counts (production and tests separately), tests run and their result, what was held or skipped, and the step 1 note on whether the remaining size will surprise a reviewer.

If the branch was already pushed with an open PR and the user asked for changes, push with the `git-push` skill (which includes the repo's pre-push checks).

## Proactive use

Offer this (one line, not a lecture) instead of waiting to be asked when: you've just finished implementing a ticket or plan and are about to commit-and-push or open a PR; a branch diff is noticeably larger than the plan or ticket suggested; or the user asks whether a PR is too big. Don't run it unprompted on a branch the user didn't ask you to push or PR.
