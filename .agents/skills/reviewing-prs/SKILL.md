---
name: reviewing-prs
version: 1.10.0
description: "Use before reviewing an existing GitHub pull request, checking whether a PR is ready to merge, or responding to requests such as \"review PR #123\", \"look at this pull request\", or \"review the PR for my current branch\". Also use to review a branch that has no PR yet (local mode), as /pr:temper does before a PR exists, or to re-review only the commits since a previous review (delta mode). Runs orchestration in the main session and directly dispatches specialized reviewers so the Claude task hierarchy stays at two layers."
---

# Reviewing Pull Requests

Run this workflow in the main conversation. Do not launch a `pr-review` agent or delegate orchestration to another agent. Assess PR complexity, directly dispatch 3 specialized reviewer subagents for medium/large PRs, and synthesize their findings. This keeps the Claude task hierarchy to two layers: main session → specialized reviewers.

**Resolve the PR:**

- If the user supplied a PR number or URL, use it.
- Otherwise, find PRs for the current branch with `gh pr list --head "$(git branch --show-current)"`.
- If exactly one PR is found, use it. If multiple PRs are found, ask which one to review.
- If none are found and the user did not name a PR, review in **local mode**: the branch diff against a pinned base, as a PR reviewer would see it. If the user named a PR number or URL that does not exist, report that and stop.

**Local mode** replaces the PR sources below with local ones; everything else is unchanged.

- **Base:** resolve it once and state it in one line (`<repo>: <base>...HEAD, N commits`), using the same order as `simplify-branch`: a user-given base ref wins; for a stacked or shared branch, the parent branch (or the last commit by someone else); otherwise the remote default branch (`git symbolic-ref refs/remotes/origin/HEAD`, falling back to `main`, then `master`). Ask once only if it is ambiguous. Keep this base for every later cycle in the same run so the diff does not drift.
- **Diff:** `git diff $(git merge-base <base> HEAD)...HEAD`, committed state only. If the tree is dirty, tell the user and stop so the review sees a stable HEAD; they can commit or stash and re-run.
- **Stop** if the diff is empty or HEAD is the default branch.

**Options from the caller** (for example `/pr:temper`):

- `skip <reviewer>`: leave that reviewer out of the panel (for example `skip ponytail`) and record it in the report as `skipped by caller`.
- `--since <sha>`: **delta mode**, see below.

**Delta mode** reviews only the fix commits since a previous review. It replaces Steps 3 to 6 as follows:

- Diff: `git diff <sha>..HEAD`. Skip the CI, comment, ticket-fetch and complexity steps; reuse the PR description (or commit messages in local mode) for intent.
- Pass the caller's requirements checklist if there is one; otherwise skip the ticket fetch.
- Dispatch in one message: Code Quality (sonnet) and Codex with `--scope branch --base <sha>`. Add Security & Performance (sonnet) only when the caller asks. Meta and Ponytail don't run.
- Give each reviewer the delta diff, the intent, and the caller's manifest, plus this instruction: "Review the fix diff. You may read any file for context, but report only problems this diff introduces or exposes."
- Synthesize with Step 7 as usual. Name the report file with a `-delta` suffix, and put `Mode: delta since <short sha>` under the Verdict line.

**Step 1 — Fetch PR Data**

In local mode, gather instead: `git diff <merge-base>...HEAD`, `git diff --stat <merge-base>...HEAD`, `git log --format='%h %an %s%n%b' <base>..HEAD`, and the branch name. There is no PR title, body, labels, CI, or comments: use the commit messages as the intent, record CI as `n/a, no PR`, and skip the two comment calls.

Determine the repository owner and name from `gh repo view --json owner,name` (or from context if already known).

Gather the PR information concurrently, following the `github-pr-routing` skill:

1. `gh pr view <number> --json number,url,title,body,state,author,labels,headRefName,baseRefName,files,additions,deletions` — metadata and changed-file summary
2. `gh pr diff <number>` — complete diff
3. `gh pr checks <number>` — CI status
4. `gh pr view <number> --comments` — general PR comments
5. `mcp__plugin_github_github__pull_request_read` with `method: "get_review_comments"` and `perPage: 100` — threaded review comments with resolution status

**Step 2 — Extract and Fetch Ticket**

Look for a ticket reference in this priority order:

1. **PR description body** — check for Linear URL: `https://linear.app/<workspace>/issue/PROJ-123`
2. **PR description body** — bare mentions matching `[A-Z]{2,10}-[0-9]+`
3. **PR title** — often prefixed like `[PROJ-123] Feature description`
4. **Branch name** — patterns like `feature/PROJ-123-description`

If a ticket is found, fetch it with `mcp__plugin_linear_linear__get_issue` **and its comments** (`list_comments`), plus the parent project or initiative description when linked and any linked spec. A later comment overrides the description.

Then build a numbered **requirements checklist** (`R1`, `R2`, ...): one item per problem to remove, acceptance or definition-of-done bullet (split compound bullets), requirement added in comments, and constraint or out-of-scope note, worded close to the ticket's. Don't invent requirements and don't drop vague ones (mark them vague). If the caller already supplied a checklist, use it instead of rebuilding. This checklist is what every reviewer and the synthesis check against.

In local mode, use the branch name and commit messages only.

If no ticket is found, proceed without ticket context.

**Step 3 — Assess Complexity**

Determine the PR's complexity tier using these guidelines:

| Signal | Small | Medium | Large |
|--------|-------|--------|-------|
| Lines changed | <50 | 50-500 | >500 |
| Files changed | 1-3 | 4-15 | >15 |
| New files | 0 | 1-3 | >3 |
| Nature | Bug fix, typo, config | Feature, moderate refactor | Major feature, new system |

These are guidelines, not hard rules. Use judgment — a 30-line auth change may warrant the full pipeline due to security sensitivity.

**Step 4 — Route Based on Complexity**

- **Small PR**: Perform a single-pass inline review yourself, AND in the same response fire the Codex Bash call:
  ```bash
  node "$(ls -t ~/.claude/plugins/cache/openai-codex/codex/*/scripts/codex-companion.mjs | head -1)" review --wait --scope branch
  ```
  (In local mode with a non-default base, add `--base <base>`.) In that same response, also launch the Ponytail Task (see **Ponytail reviewer** in Step 6).
  Then proceed to **Step 7** with your inline analysis, Codex's output, and Ponytail's output as inputs to the synthesis. Codex and Ponytail always run; small PRs can be small-but-critical (auth, migrations), and second-opinion value is the same regardless of PR size.
- **Medium or Large PR**: Continue to **Step 5**.

**Step 5 — Read Reviewer Prompts**

Read all 3 reviewer prompt files from `~/.agents/agent-prompts/pr-review/`:
- `meta.md`
- `code-quality.md`
- `security-and-performance.md`

Also read the latest installed ponytail-review skill for the Ponytail reviewer:

```bash
cat "$(ls -t ~/.claude/plugins/cache/ponytail/ponytail/*/skills/ponytail-review/SKILL.md | head -1)"
```

**Step 6 — Dispatch Specialized Reviewers (Including Codex and Ponytail)**

Launch 5 parallel review sources directly from the main session in a single response so they run concurrently:

- 3 Claude Task subagents using `subagent_type: "general-purpose"` (Meta, Code Quality, Security & Performance); each prompt combines the reviewer's instructions with the relevant PR context.
- 1 Ponytail Task subagent (see **Ponytail reviewer** below).
- 1 Codex review via Bash, invoking the codex-companion runtime against the branch diff:

```bash
node "$(ls -t ~/.claude/plugins/cache/openai-codex/codex/*/scripts/codex-companion.mjs | head -1)" review --wait --scope branch
```

In local mode with a non-default base (a stacked branch or a user-given ref), add `--base <base>` so Codex reviews the same diff as the Claude reviewers.

The Codex call resolves the codex-companion script from the plugin cache at invocation time (latest installed version wins, robust to upgrades). `CLAUDE_PLUGIN_ROOT` is intentionally NOT used here because this agent is a user agent, not a component of the codex plugin, so that variable is unset at Bash time. Codex's review covers the same branch diff vs the default base that Claude reviewers see. It acts as a second LLM perspective on the same code, not a different review framing.

**Domain reviewers:** check the agent types available in this session. If an agent's description says it reviews the design or code of a technology, framework or area that this diff touches, launch it as one more Task in the same message (its own `subagent_type`, the same Task prompt structure, and the model from its own definition). Pick only agents whose stated domain the diff clearly touches, not general reviewers. If none match, skip this step and don't mention it. Domain reviewers don't run in delta mode. Their findings dedup and rank like any other reviewer's, and each one gets a line in the PR Overview, like Codex does.

**Ponytail reviewer:** a `general-purpose` Task on `sonnet` for every tier (Small included). Its prompt is the ponytail-review SKILL.md body (frontmatter stripped) plus the full PR diff, using the same Task prompt structure below. It hunts over-engineering only (delete / stdlib / native / yagni / shrink) and ends with `net: -<N> lines possible.` or `Lean already. Ship.` If the `cat` above finds no file, skip the Task and record Ponytail as `unavailable — plugin not installed`.

Mix Bash and Task tool calls in the same parallel response. Claude Code will execute them concurrently.

**Model selection per tier:**

| PR Complexity | Meta | Code Quality | Security & Performance | Codex | Ponytail | Synthesizer |
|---|---|---|---|---|---|---|
| Medium | sonnet | sonnet | sonnet | (default) | sonnet | current main-session model |
| Large | sonnet | opus | opus | (default) | sonnet | current main-session model |

Set the `model` parameter on each Task accordingly. Meta always uses `sonnet`. Codex uses its built-in review model. Pass no model flag.

**What context to pass to each reviewer:**

- **Meta**: PR metadata (title, description, author, labels, branch), CI check status, PR comments/reviews, list of changed files (names only). Do NOT include the diff. In local mode, pass the branch name, commit messages, the pinned base, and the `--stat` file list instead.
- **Code Quality**: The full PR diff AND the PR description (for understanding intent).
- **Security & Performance**: The full PR diff AND the PR description (for rollout/deployment context).
- **Requirements checklist** (when a ticket exists): append it to the Code Quality and Security & Performance prompts, with this instruction: "Check the diff against these requirements. List each requirement the diff misses, only partly covers, or contradicts, with file:line evidence (Code Quality owns this). Tag every finding you report as `toward R#` (fixing it moves the code closer to a requirement), `away from R#` (the obvious fix would move it away from, or the code already deviates from, a requirement), or `neutral`." Meta doesn't see the diff, so it doesn't check coverage.
- **Codex**: No prompt context needed. `--scope branch` resolves the diff against the default base from the working tree. Codex reads the diff itself.

Each Task prompt should be structured as:
```
[Paste the reviewer prompt file content here]

Do not launch subagents. Perform this review yourself and return your findings directly to the parent session.

---

## PR Context

[Paste the relevant context here]
```

Launch all 4 Tasks (plus any matching domain reviewers) AND the Codex Bash call directly from the main session in a single message so they run in parallel.

**Step 7 — Synthesize Unified Report**

Collect findings from all sources:
- Medium/Large PRs: 3 Claude Task reviewers (Meta, Code Quality, Security & Performance) + Codex review output + Ponytail output.
- Small PRs: your inline analysis + Codex review output + Ponytail output.

Codex's output is prose with structured findings (severity, file:line refs, recommendations). Treat it as one more reviewer source for dedup and merge purposes. Deduplicate findings that overlap across reviewers. Rank by severity.

The output has two parts: a **full report written to a file** (Step 7a) and a **short summary shown in chat** (Step 7b). Never print the full report in chat.

**Step 7a — Write the full report to a file**

Write it to `~/.cache/pr-reviews/<repo>-<pr-number>.md` (overwrite if it exists); in local mode use `<repo>-<branch with / replaced by ->.md`, and in the same Bash call prune old reports so they never pile up:

```bash
mkdir -p ~/.cache/pr-reviews && find ~/.cache/pr-reviews -name '*.md' -mtime +30 -delete
```

The file is the working record the chat summary is built from, and what "expand <ID>" and later comment drafting read. Keep it lean: no quality scores, no Strengths section, no per-dimension tables. Use this format:

```markdown
# <repo> #<n>: <title>   (local mode: `# <repo> <branch>: vs <base>`)
Verdict: <Approve | Approve with comments | Request changes>, <one sentence why>
Risk: <Low | Elevated | High | Critical>, <one sentence: scale, blast radius, sensitivity, reversibility>
CI: <passing | failing: check> · Ticket: <link, one-line goal; omit if none>
Codex: <ran, N findings (X unique) | ran, no findings | unavailable, <reason>> · Ponytail: <ran, net -N lines possible | ran, lean already | unavailable, <reason>>

## Outstanding comments
[Unresolved human and bot comments, one line each. Omit if none.]

## Requirement gaps
[Taken from Code Quality's coverage check, not guessed at synthesis. Each requirement the diff misses, partly covers or contradicts, as `R#: what the ticket says; what the code does; file:line`. One line each, each given an ID below if it needs action. Omit if none. Never recommend "skip" for one of these: the caller or the user decides.]

## Findings
One entry per finding, ordered Blocking, Your call, Nit. Every entry needs an ID prefix: `C#` for blocking-severity, `I#` for important, `S#` for suggestions, so the user can say "expand I2" or "post C1".

### [I1] <Concern category>: <plain-English problem>
- Tier: <Blocking | Your call | Nit>
- Where: file:line
- Example: <concrete trigger, then consequence>
- Ticket: <toward R# | away from R# | neutral>; omit when there is no ticket
- Confidence: <confirmed in code | inferred, not run | Codex only>
- Cost to fix now: <small | medium | large>, <few words: e.g. "3 lines in a file this PR already changes", "needs a schema change">
- Recommended: <fix in this PR | comment | approve with a rollout condition | follow-up ticket, <who files it and why it can wait> | skip>
- Comment draft: <written with the `jeff-github-review-voice` skill, `Nit:` prefix for non-blocking; "n/a" for skip>

## Dropped
[One line each: findings considered and dropped, with the reason. Omit if none.]
```

**Synthesis Rules:**
- If multiple reviewers flag the same issue, keep only the most detailed version and note which reviewers flagged it
- Codex is one of the reviewers for dedup purposes. If Codex and a Claude reviewer flag the same issue, dedup as you would across two Claude reviewers. If Codex flags an issue no Claude reviewer caught (or vice versa), keep it. That's exactly the second-opinion value.
- Track two counts for the PR Overview Codex line: `N` = total findings from Codex that survived dedup into the final report, `X` = of those, how many were unique to Codex (not also flagged by any Claude reviewer). `X` is the second-opinion signal — when it's consistently 0, Codex isn't earning its keep on this PR mix.
- Ponytail findings dedup the same way, and `X` means the same thing: findings no other reviewer flagged. Tag them **Simplicity** and file them as Suggestions by default, keeping the ponytail tag and replacement in the text (e.g. `**[S2] Simplicity**: yagni: AbstractRepository with one implementation, inline it (repo.py:88)`). Promote to Important only for a new dependency that stdlib/native already covers, or a cut of roughly 30+ lines. Never drop a Ponytail finding because a Claude reviewer called the same code fine; disagreement is the signal.
- Findings severity: Critical > Important > Suggestion (Critical maps to Blocking; Important to Blocking or Your call; Suggestion to Nit). Promote any finding to Critical if it could cause data loss, security breach, or production outage.
- If a findings section has no items, omit it entirely — do not include empty sections
- Tag each finding with a concern category in bold: **Security**, **Performance**, **Correctness**, **Reliability**, **Maintainability**, **Simplicity**, or **Convention**. These replace reviewer source tags.
- **Risk line**: Synthesize scale from Meta's change metrics and blast radius, sensitivity and reversibility from Security & Performance's risk signals into one sentence. For small PRs, assess all four yourself.
- **Choose the disposition by cost against consequence.** Fix in this PR when the cost to fix now is small (a few lines, files the PR already touches), or when it is a prod risk at any cost. Follow-up ticket when the cost is medium or large AND the consequence is real (data, money, on-call pain); say who files it and why it can wait. Skip when the consequence is small and the cost is medium or large.
- **At most 2 follow-up tickets per review.** This caps backlog tickets, not changes requested in the PR. A third candidate is either more important than it looked (make it fix-now) or a skip.
- **Pre-existing issues default to skip.** Recommend a follow-up for one only when the ticket's acceptance criteria depend on it.
- **Be decisive.** Every finding gets exactly one recommended action. Do not list a finding without saying what to do about it. If you cannot recommend anything, drop it. Findings no one would say out loud in a review go in Dropped, not in the report.
- End on a constructive note with clear next steps

**Step 7b — Show the chat summary**

The chat output is a decision aid built from the file: the few findings the user must act on, each readable on its own, plus a count of the rest. Use this shape in plain markdown (not a code block):

```
Recommended verdict: <Approve | Approve with comments | Request changes>, <one sentence why>.
<One sentence: what the PR does.> CI <green | failing: check name>. Risk: <label> (<few-word reason>).

BLOCKING
C1. <Plain-English problem: what breaks, not what to change.>
- Example: <concrete trigger, then consequence> (<file:line>)
- Confidence: <confirmed in code | inferred, not run | Codex only>
- Cost to fix now: <small | medium | large>, <few words>
- Recommended: <the fix, in this PR>

YOUR CALL
I1. <problem>
- Example: ...
- Confidence: ...
- Cost to fix now: <small | medium | large>, <few words>
- Recommended: <fix in this PR | comment | approve with a rollout condition | follow-up ticket, <why it can wait> | skip>

NITS (at most 2)
- S1 <one line> (my pick because <reason>)

In the file only: <N> more (<counts by type>). Say "expand <ID>" for any.
```

Rules for the summary:
- **Verdict first, and consistent.** The verdict line must match the tiers: any BLOCKING item means "Request changes"; none means "Approve" or "Approve with comments". Never say "nothing blocks" above a blocking list.
- **Tier by the decision the user must make.** BLOCKING: must be fixed before merge. YOUR CALL: reasonable people could differ, and each item carries a recommendation. NITS: pick the best one or two and drop the rest. Omit an empty tier. If nothing needs action, write `Nothing blocking.` and stop after the verdict.
- **At most 5 items reach the user, counting nits.** Fewer is fine; never more. Pick by priority: BLOCKING first, then by impact, preferring the findings the user would actually say out loud in a review. A stack review counts as one review. Everything else becomes the "In the file only" count.
- **BLOCKING requires "confirmed in code".** Read the cited lines before listing a finding there. If it is only inferred or came from Codex alone, put it under YOUR CALL with that Confidence label.
- **Findings stand alone.** Name the problem and its trigger in plain words. Do not cite finding IDs from other reviews, ticket caps, thresholds or jargon without a clause explaining them. Use the file's `C#/I#/S#` IDs as the labels so "expand <ID>" works.
- **Keep process notes out of chat.** "Checked by hand", "Not checked" and "Dropped as decided" appear only when they change the verdict. Ticket context, outstanding comments, Codex/Ponytail status and Dropped stay in the file.
- **Each fact appears once.** Do not restate action items in a closing summary.
- When the user says "expand <ID>", answer from the file's full entry for that ID.

Comment drafts: after the chat summary, only when the user asks for comments, draft them with `jeff-github-review-voice`, show them, and ask "Want to edit any of these before they go into the pending review?" Drafts stay in the file so the voice skill's refine mode can compare them with what gets posted.

**Important Reminders:**
- Always start by fetching the diff (the PR's, or the pinned local one) — never review without it
- If the Codex Bash call fails (non-zero exit, permission denied, codex CLI not installed, auth missing, timeout), do not block the review; proceed with the Claude reviewer outputs only. Record the failure in the PR Overview Codex line as `unavailable — <reason>`, citing the most specific cause you can extract from the bash output (e.g. `permission denied`, `auth missing`, `non-zero exit: 1`). Do not retry.
- Same for the Ponytail Task: if it fails, proceed without it and record `unavailable — <reason>`.
- Be thorough but concise. Quality over quantity in findings.
- Distinguish blocking vs non-blocking issues clearly
- Acknowledge good decisions and well-written code
- If everything looks good, say so — do not invent problems
- Use file:line references for all code-specific findings
- **Prefix codes are non-negotiable.** Every finding MUST carry its `C#`, `I#` or `S#` ID. This is how the user references items in followup conversation; a review missing these IDs is a defective review. Before emitting the final report, scan every finding and confirm it has its ID. If you catch a missing or wrong prefix, fix it before sending.


## Walkthrough Offer

After the chat summary, end with one line: `Walk through them one by one? (y/n)`. On yes, or whenever the user says they don't follow a finding, use the `finding-walkthrough` skill on the summary's findings (all of them if the user asks), reading each one's full entry from the report file. On someone else's PR its outcome is a comment draft. On the user's own PR, it's a fix. Skip this line when the summary says `Nothing blocking.` and has no findings. The caller can turn the offer off (for example `/pr:temper`, which presents its own interrupts).

## Smoke Test

Don't offer one. When the user asks for a smoke test:

1. Re-read the PR description and briefly assess what its test plan covers, what it misses, and whether any steps are stale or could pass despite a regression. If there is no test plan, say so.
2. Build a focused smoke-test plan covering the golden path and identified gaps. For each step, state the action, expected result, and why it matters.
3. Ask the user to approve or adjust that plan before execution.
4. Run automatable steps directly. Guide the user through manual steps and record their reported results.
5. Summarize steps passed and failed, observed versus expected behavior, any new issues, and whether the results change the review verdict.

## Posting Comments

The review itself posts nothing to GitHub. When the user then asks to post, leave, or push comments (for example "post C1 and I2", "leave those as comments"), follow the "Commenting on a PR you're reviewing" procedure in the `github-pr-routing` skill: inline comments go into a pending review and the review stays unsubmitted. Draft each comment body with the `jeff-github-review-voice` skill. Never submit the review, add a verdict, or post a general PR comment unless the user names that exact action.
