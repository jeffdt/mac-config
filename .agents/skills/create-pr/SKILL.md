---
name: create-pr
version: 1.4.0
description: This skill should be used when a slash command needs to create a pull request, or when autonomously deciding to "create a PR", "open a pull request", "create a draft PR", "submit for review", or "send this for review". It must also be loaded before running any `gh pr create` command as part of a larger workflow, including after completing implementation, executing plans, or wrapping up branch work. All PRs must be created as drafts with short, natural descriptions. Even when PR creation feels like the final step of a bigger task, this skill defines critical rules for draft mode, ticket linking, preflight checks, and description formatting that must be followed.
---

# Create PR Workflow

Standardized workflow for creating pull requests as drafts with natural, concise descriptions and proper ticket linking.

## Context Requirements

This workflow requires the following context:
- Current branch name
- Git status
- PR template (if one exists in the repo)

**If invoked by a slash command:** This context is typically pre-computed and already present. Reference the existing context rather than re-running commands.

**If invoked standalone:** Gather the required context first:
```bash
git branch --show-current
git status
cat .github/pull_request_template.md 2>/dev/null || echo "No PR template found"
```

## Step 1: Check for Customization

Check if a Skill named `formatting-prs` exists. If found, incorporate its guidance into the PR title and description.

## Step 2: Preflight Checks

Run these checks in sequence before the quality pass. All checks are **fix-forward**: if something fails, diagnose and fix it, then re-run. Only surface the failure to the user (via AskUserQuestion) if you are genuinely stuck after a reasonable attempt.

If any check produces fixes, stage and commit them (using the `git-commit` skill) before moving to the next check.

### 2a. Test Suite

1. Detect the test command from repo context: Makefile targets, package.json scripts, CLAUDE.md instructions, repo-level skills, or conversation context. If no test command is identifiable, skip this check.
2. Run the test suite.
3. On failure: read the output, diagnose the root cause, fix the code, and re-run. Repeat until green.

### 2b. Build / Typecheck

1. Detect the build, compile, or typecheck command from the same sources as tests.
2. If no identifiable build step exists (e.g., a pure Python repo with no compilation), skip this check.
3. Run the build.
4. On failure: diagnose and fix, same loop as tests.

### 2c. CODEOWNERS

1. Check if `.github/CODEOWNERS` exists in the repo. If not, skip entirely.
2. Identify files added on the branch: `git diff --diff-filter=A --name-only main...HEAD` (fall back to `master`).
3. For each added file, check whether its path is covered by an existing CODEOWNERS pattern. If a global `*` pattern exists that maps to an appropriate team, all files are covered.
4. If uncovered files exist: add CODEOWNERS entries using the team the repo's existing entries or a global `*` pattern already use for similar paths; if none is evident, ask the user. Stage and commit.
5. Only ask the user (via AskUserQuestion) if the team assignment is genuinely ambiguous (e.g., files span multiple obvious team boundaries).

## Step 3: Requirements Check

Before simplifying, invoke `/pr:verify` to vet the diff against the ticket's problem statement, definition of done and acceptance criteria. Skip it only when there is no ticket and no plan or spec (and in repos with `.claude/local/skip-ticket`). Close any Partial or Missing gaps it reports (fix the code, or ask the user whether to drop the requirement), then continue. Carry its post-merge validation items and any dropped requirement into the PR description in Step 7, in one line each.

## Step 3b: Simplify Pass

After the requirements check, invoke `/pr:simplify`. It gut-checks the diff size against the plan or title, runs independent simplicity reviews, applies the cuts they agree on, and commits them. Wait for it to finish (including any disagreements it asks the user about) before proceeding. If it changed behavior, re-run `/pr:verify` once.

## Step 4: Verify Branch Status

- Verify not on `main` or `master` - if so, stop and inform the user
- If branch is not pushed to remote, push it first with `git push -u origin <branch-name>`

## Step 5: Analyze the Changes

- Run `git log main...HEAD` (or `master`) to see all commits on this branch
- Run `git diff main...HEAD` (or `master`) to see the full diff
- Understand what problem or feature is being addressed

## Step 6: Link the Ticket

**If `.claude/local/skip-ticket` exists in the repo root:** Skip this step entirely. Proceed without a ticket link.

Otherwise:

1. If the ticket is already known (passed as an argument or mentioned in conversation context), use it.
2. If not known, invoke `/ticket:find` with no arguments to auto-detect the ticket from branch name, commits, and conversation.
3. If auto-find returns a ticket, use it.
4. If auto-find returns "none" or no match, ask the user to provide a ticket identifier manually. Accept "none" if they confirm.
5. Place the ticket link at the **beginning** of the PR description using Linear's trigger phrase.
6. Format the ticket line as one of:
   - `Closes {TICKET-URL}` when this PR completes the ticket and no follow-up PRs are expected.
   - `Part of {TICKET-URL}` when this PR is one PR in a sequence for the ticket, or when follow-up PRs are expected.
7. Default to `Part of` if the PR is clearly a phase, migration step, scaffold, partial implementation, or otherwise does not finish the whole ticket.
8. If unsure whether the PR completes the ticket, ask the user whether to use `Closes` or `Part of`.
9. If the user confirmed "none", proceed without a ticket link.

## Step 7: Write the PR Description

Write a short, natural paragraph (2-4 sentences) explaining **why** the change exists and any non-obvious decisions. The diff shows *what* changed — the description should explain *why* and anything a reviewer wouldn't infer from the code alone.

**Tone:** Natural and conversational, not robotic or formulaic. No headers or bullet-point inventories unless the repo template requires them.

**Do NOT include any of the following — reviewers can see these from the diff and CI:**
- File counts, line counts, or change statistics
- Lists of files changed or modules touched
- Test counts, pass/fail status, or coverage metrics
- Bullet-point enumerations of every change made
- "What changed" / "Changes Made" / "Files Modified" inventories
- Section headers like "Testing", "Summary", "Changes" (unless repo template requires them)
- Self-evaluation ("clean", "robust", "comprehensive", etc.)

**Follow the repo's PR template structure if one exists.** When no template is present, the description is just the Linear trigger line from Step 6 (`Closes ...` or `Part of ...`) followed by the paragraph. If a template has a Linear, ticket, issue, or description field, put the trigger line there so Linear can auto-link it.

## Step 7b: Codex Concision Pass

Every drafted or rewritten PR description gets a Codex tightening pass before it is posted. Do not skip it because the draft already looks short.

1. Write the draft title and body to `<scratchpad>/pr-draft.md`.
2. Write a brief to `<scratchpad>/pr-concise-brief.md`:

   ```
   <task>
   Make this PR description more concise. Do not edit, commit, or push anything.
   Draft: <scratchpad>/pr-draft.md. Diff for fact-checking: git diff origin/<base>...HEAD.
   Cut every sentence a reviewer could infer from the diff, plus hedging, filler, and restated context. Keep the why, non-obvious decisions, risks, and anything a reviewer must act on.
   Keep verbatim: the Linear trigger line, template headers and fields, links, and attribution lines.
   No em dashes. Plain, natural tone.
   </task>
   <structured_output_contract>
   Return only the revised title and body, nothing else.
   </structured_output_contract>
   <grounding_rules>Do not add claims that are not in the draft or the diff.</grounding_rules>
   ```

3. Run it in the foreground from the repo (Bash timeout 600000):

   ```
   node "$(ls -d ~/.claude/plugins/cache/openai-codex/codex/*/ | tail -1)scripts/codex-companion.mjs" task --prompt-file <scratchpad>/pr-concise-brief.md > <scratchpad>/pr-concise-out.txt 2>&1
   ```

4. Use Codex's version from the tail of the output file. Check that it kept the trigger line and template fields, and that it dropped nothing a reviewer needs; restore anything it lost.
5. If Codex fails (exit 137, revoked token, no usable output), tell the user, then tighten the draft yourself against the same brief. Never post silently without the pass.

## Step 8: Create the PR

Use `CREATE_PR_SKILL=1 gh pr create --draft` to create a draft PR. The prefix is required: a hook blocks `gh pr create` without it so PRs can't skip this workflow.
- Set the base branch to `main` or `master` (whichever exists)
- Use the generated title and description

After the PR is created, inform the user with the full PR URL (see Guidelines below on how to display it).

## Guidelines

- **No conventional commit prefixes** in PR titles — no `feat:`, `fix:`, `chore:`, `refactor:`, etc. Just write a clear, imperative title (e.g., "Add cache TTL for insights queries" not "feat: Add cache TTL for insights queries")
- Let the diff speak for itself — the description adds context the diff can't provide
- Always create as draft — the user can mark ready when appropriate
- Always attempt to find a ticket via auto-find before asking manually. Accept "none" only as an explicit user override
- Follow the repository's PR template if it exists
- **Always display the full PR URL as the visible text**, whether as plain text or as a hyperlink whose anchor text is the URL itself (e.g. `https://github.com/<org>/<repo>/pull/123`, linked or not). Never hide the URL behind a bare `#123` reference or any other anchor text that isn't the URL. This applies to the initial "PR created" message and to every later summary in the session that mentions this PR, including post-compaction summaries: the full URL must always be visible somewhere in the text so it can be copied straight out of the terminal.
