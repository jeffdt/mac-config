---
description: "Review-fix-review loop: temper a PR (or a branch with no PR yet) through repeated cycles until it's solid, running autonomously and interrupting only on surprises"
allowed-tools: Bash, ToolSearch, Read, Edit, Write, Grep, Glob, Task, AskUserQuestion
runInPlanMode: false
---

## Pre-computed Context

- Current branch: !`git branch --show-current`
- PR info: !`gh pr view --json number,url,title,body,state,author 2>&1 || echo "NO_PR_FOUND"`
- Temper manifest: !`bash ~/.claude/scripts/read-temper-manifest.sh`

## Flow

This is a **loop**, not a linear sequence. It runs on its own while the user does other things. Follow this state machine:

```
INIT → REVIEW → TRIAGE ──┬── findings exist ──→ PLAN → [interrupt check] → FIX ──→ REVIEW (loop back)
                          │
                          └── nothing to fix ──→ VERIFY ──┬── gaps ──→ PLAN
                                                       └── none ──→ SIMPLIFY → FINAL_REVIEW → DONE
```

Critical invariants:
- **FIX always loops back to REVIEW.** Never go from FIX to SIMPLIFY. Never go from FIX to DONE.
- **VERIFY is only reachable from TRIAGE** when there are no findings worth fixing (it also runs alongside round 1, see REVIEW). SIMPLIFY is only reachable from VERIFY with no gaps.
- **Code is written only after a plan exists in the manifest and has passed the interrupt check.** The plan is always shown and recorded. It does not wait for approval unless an interrupt trigger fires.
- **Never push, open a PR, or post anything to GitHub or Linear.** Temper changes the local branch only.

## Interrupting the user

The user wants fixes made while they are away, so work through routine rounds without asking. Stop and call `AskUserQuestion` (naming the trigger, showing the plan, and waiting) only when one of these is true:

0. **A ticket deviation. This always interrupts, in every round and for every outcome (fix, skip or decline).** A review finding, a "Requirement gap", or a VERIFY gap says that something the ticket, plan or spec asks for is missing from the code or done differently, or that the obvious fix for a finding would move the code away from it, and the manifest doesn't record a decision **by the user** to leave it out. "The original implementation didn't have it" and "the reviewer recommended skipping it" are not decisions. Don't classify it as Skip, Declined or Low-hanging fruit, and don't fold it into an auto-approved plan: put the deviation to the user on its own, state what the ticket says and what the code does, and let them choose to add it, drop it, or amend the ticket. A decision made earlier in this conversation counts once it is written to the manifest as `decided by: user`.
1. **A contradiction.** A finding is Contested (the reviewer re-flagged something already in the manifest); a planned fix would reverse a Fixed entry or conflict with a Declined decision, the ticket, the plan or spec; or two findings need incompatible fixes.
2. **The change set or behavior would meaningfully change.** A fix alters behavior, a public contract or API, the data model or a migration, config or flag defaults, or concurrency, ordering or determinism semantics beyond what the PR already does; drops or narrows a ticket requirement; adds a dependency; touches a directory the original diff didn't; or the fix batch exceeds 150 changed lines or 6 files.
3. **A surprise.** The reviewer rates a finding as a possible security hole or data loss; a finding has several reasonable fixes with different tradeoffs and no clear pick; tests fail in a way the fix doesn't explain, or still fail after one repair attempt; a round has more Must Fix items than the one before it; a new instance of a kind of finding shows up after a sweep already fixed that kind (see Convergence); or Blocking findings are still open after round 3.
4. **The judge disagrees.** A Codex judge run (see PLAN) rules against a call the plan made on its own: it finds a declined finding real, or a planned fix wrong or against the ticket.

If none of these is true, print the plan, record it in the manifest as auto-approved, and continue. After the user answers an interrupt, record the decision in the manifest so it isn't asked again.

When a trigger fires, present each item that needs the user as a card from the `finding-walkthrough` skill (the user's own PR, so the outcome is a fix), one at a time, and wait for each answer. Routine rounds stay silent and don't use the cards. After the last answer, carry on with the loop.

## States

### INIT

Resolve the PR from pre-computed context. If NO_PR_FOUND, run in **local mode**: temper the branch before any PR exists, so fix cycles cost no CI runs and reviewers get a clean PR.

Local mode pins its anchor once, here, and reuses it for every cycle:

- **Base:** resolve and state it in one line (`<repo>: <base>...HEAD, N commits`) following the base order in the `reviewing-prs` skill (user-given ref, stacked parent, then remote default branch). Record it in the manifest header.
- **Diff:** `git diff $(git merge-base <base> HEAD)...HEAD`, committed state only. If the tree is dirty, ask the user to commit or stash first, so each cycle reviews a stable HEAD.
- **Manifest key:** the branch, at `.claude/local/temper-manifests/branch-{branch with / replaced by -}.md`. If a PR is opened later, rename it to `pr-{number}.md`.
- Everywhere below, "the PR diff" means this pinned diff, and `/pr:review` runs in local mode against the pinned base.

The temper manifest tracks what has been flagged, fixed, declined, and contested across cycles. With a PR it lives at `.claude/local/temper-manifests/pr-{number}.md`; in local mode see the key above. It is included in pre-computed context above. Manifest categories:

- **Fixed**: findings that were addressed and how
- **Declined**: findings that were intentionally skipped and why. Tag each entry `decided by: user` or `decided by: agent`; only a user decision can suppress the ticket-deviation interrupt.
- **Contested**: findings where the reviewer re-flagged something already in the manifest. These are genuine tradeoffs that need user input, not simple oscillation.
- **Auto-approved**: each round's plan that ran without an interrupt, so the user can audit it afterwards

The manifest header also holds the run state:

```
Round: <n>
Round 1 reviewed: <sha>
Round 1 risk: <label from the review report>
Last reviewed: <sha>
Full suite passed at: <sha>
Test commands: targeted: <how to run one module or class>; full: <whole suite>
```

Create `.claude/local/temper-manifests/` if it doesn't exist. If the manifest has content (not "first temper run"), this is a resumed session: pass its contents to the reviewer so it knows what's already been addressed.

If the PR or branch has a ticket (PR body, title, branch name, or the user), build the **requirements checklist** once here, following steps 1 and 2 of the `verify-against-ticket` skill (issue, all comments, parent project, linked specs; later comments override). Store it in the manifest under `Requirements`, numbered `R1`, `R2`, ..., and record any user decision about a requirement beside it. It is the run's single reference for "what the ticket says", used by every review, triage and plan check below. If there is no ticket, record that and carry on.

Read the repo's AGENTS.md, CLAUDE.md and README once and record the targeted and full test commands in the header. Don't guess a build tool.

→ Go to **REVIEW**

### REVIEW

Pick the mode:

- **Full panel**: round 1, a delta that trips an escalation rule below, or a FINAL_REVIEW that meets its own escalation conditions.
- **Delta**: every other round. Run `/pr:review --since <last-reviewed-sha>`, which reviews only the commits since the previous review.

Escalate a delta to the full panel when `<last-reviewed-sha>..HEAD` has more than 150 changed lines, more than 6 files, or touches a directory the original diff didn't. Add Security & Performance to a delta when the previous round fixed a Security, Performance or Reliability finding.

Run `/pr:review` for the PR number (in local mode, with the pinned base as its argument). Always tell it `skip ponytail`: SIMPLIFY owns simplicity, and Ponytail would otherwise run three times in a temper. Also tell it to skip the walkthrough and smoke test offers, because temper runs unattended.

In round 1, also start `/pr:verify` in the same message. Both are read-only. Its gaps join the first TRIAGE.

Pass the temper manifest contents, including the requirements checklist, into the review instruction as prior cycle context. This applies to delta rounds too, so every review checks against the ticket. Tell the review flow:
- Treat Fixed and Declined manifest entries as context, not automatic suppression.
- If a current issue overlaps a prior manifest entry, still report it, but mention the prior decision so TRIAGE can classify it as Contested.
- Return only the synthesized review report into the main conversation. Keep child reviewer artifacts in subagent output files and avoid pasting raw reviewer transcripts.

After every review, write the reviewed HEAD sha to `Last reviewed` in the manifest header and increment `Round`. After round 1, also record `Round 1 reviewed` (the sha) and `Round 1 risk` (the report's Risk label).

→ Go to **TRIAGE**

### TRIAGE

The review report already gives every finding a tier and a recommended action, so triage inline from it unless a finding overlaps a manifest entry.

**Ticket alignment comes first and is never classified mechanically.** Compare every finding with the manifest's requirements checklist, using the report's `Ticket:` tags as a starting point and checking them yourself. A finding tagged `toward R#` is at least Must fix, because it closes a gap. A finding tagged `away from R#`, or whose obvious fix would move the code away from a requirement, is a deviation, not a normal fix, and so is any "Requirement gap". Any finding or "Requirement gap" in the report that says the code lacks or contradicts something the ticket, plan or spec requires is a **Ticket deviation**, whatever tier or recommended action the report gave it. It goes to PLAN as its own item and always interrupts (see trigger 0), unless the manifest holds a `decided by: user` entry for it.

**Convergence.** These rules keep the loop from churning. Apply them before classifying, except to ticket deviations and to findings rated a possible security hole or data loss, which always go through:
- **Skip list.** Skip, with a one-line reason recorded as Declined (`decided by: agent`): a finding in code the branch didn't change, unless the branch's change is what breaks it; a request to add logging, metrics or telemetry; defensive hardening against a case the types, callers or validation already rule out; a style nit the repo's linters don't enforce.
- **Late findings.** From round 2 on, skip a non-Blocking finding in code that hasn't changed since round 1: the round 1 review already saw that code.
- **Sweep.** When fixing a finding, search the whole PR diff for the same pattern and fix every instance in the same batch, so reviewers don't find them one per round. Record the kind in the manifest. A new instance of a kind already swept is a surprise (trigger 3): that kind may have no end.
- **Budget.** At most 3 rounds. In round 3, fix only Blocking findings; decline the rest. Blocking findings still open after round 3 interrupt.

**No overlap with the manifest:** classify the remaining findings mechanically.
- **Must fix**: Blocking findings, and Your-call findings whose recommendation is "fix in this PR".
- **Low-hanging fruit**: Nits whose cost to fix is small.
- **Skip**: everything else (comment, follow-up ticket, skip).
- Spec conformance is not a shield. "Matches the spec" is not a reason to skip a finding; the spec is a plan, not a contract. The only exception is an explicit cross-system contract (API boundaries, multi-repo interfaces), which is Must Fix but flagged as possibly needing coordinated changes.

**Any overlap with the manifest:** dispatch a fresh Task subagent (model: sonnet, no tools) so it isn't biased by prior cycles. Give it only the review report and the manifest, never the diff, and give it the Convergence rules and the round number, and ask it to classify each finding as Ticket deviation (the code lacks or contradicts something the ticket, plan or spec requires; never Skip), Must fix, Low-hanging fruit, Contested (re-flags a Fixed or Declined entry; say whether it looks like oscillation or a legitimate tradeoff the first decision got wrong), or Skip, with a one-line reason each. Use the same spec-conformance rule.

**Log every decision.** Append one JSON line per finding decided in TRIAGE to `~/.local/share/agent-reviews/fix-decisions.jsonl` (create it if missing): `{"date", "repo", "pr", "round", "source" (the reviewer, review bot, e2e run or person that raised it), "severity", "kind" (short slug, e.g. missing-null-check, add-logging), "decision" (fix, skip, defer, ask), "rule" (skip-list, late, budget, or none), "decided_by" (agent or user), "reason"}`. It's how we learn later which kinds of finding are worth fixing.

Then route:
- Must fix, Low-hanging fruit or Contested items exist → **PLAN**
- Otherwise → **VERIFY**

### PLAN

Write a numbered plan listing each finding and its concrete fix. Call out any Contested findings separately with the original decision and the reviewer's new objection.

**Judge the decisions that matter.** Run a Codex judge (the `codex-review` skill, "Judge a decision") on up to 3 items per round, in this order: items that will go to the user as interrupt cards; Must fix findings the plan declines or skips; Must fix fixes in an auto-approved plan that are more than a one-line change. Skip Low-hanging fruit and Skip items. Give each decision its own run so it gets full depth; put two in one run only when they touch the same code path. Start the runs together in the background (`run_in_background`, at most 3 at once), then fix the items that aren't being judged while they run, and pick up the judged items once their verdicts are in. If a run is killed (exit 137), run the rest one at a time. When Codex is the only reviewer that raised a finding, confirm it's real yourself in the code and tell the judge to skip its question 1, so Codex doesn't grade its own finding; it still judges the fix and the ticket. Record each verdict in the manifest next to its item, and fold it into the item's card (with any correction to the plan's reasoning) when one goes to the user.

Run the interrupt check from "Interrupting the user" against the plan.

- **A trigger fires:** say in one line why you stopped (`{trigger}`), then walk through the items that tripped it with `finding-walkthrough` cards and **STOP** after each. Items in the plan that didn't trip a trigger are listed once, briefly, as going ahead. Don't continue until every card is answered. If an answer changes the plan, revise it and record it.
- **No trigger:** show the plan, add it to the manifest under Auto-approved, and go straight to **FIX**.

### FIX

Implement the planned fixes, then:

1. Run only the tests for the modules and classes the fixes touched, using the targeted command from the manifest header. Fix any failures before continuing (see the interrupt triggers for repeated failures).
2. Commit the batch (use the `git-commit` skill) so the next delta is `<last-reviewed-sha>..HEAD`.
3. Update the temper manifest:
   - **Fixed**: what was addressed and how
   - **Declined**: what was intentionally skipped and why
   - **Contested**: tradeoff decisions the user resolved, with the rationale, so future cycles don't reopen them

→ **Go back to REVIEW.** Do not go to SIMPLIFY. Do not go to DONE. The loop must re-review to verify fixes didn't introduce new issues.

### VERIFY

**Prerequisite:** You may only enter this state from TRIAGE when there were no findings worth fixing. If you just came from FIX, you are in the wrong state: go to REVIEW instead.

The round 1 `/pr:verify` already ran alongside the first review. Re-run it whenever a FIX has happened since it last ran, because delta rounds only see the fix commits. Skip to **SIMPLIFY** if the PR has no ticket, plan or spec, or if VERIFY already ran clean and no FIX has happened since.

- Partial or Missing requirements are Ticket deviations: go to **PLAN**, where they always interrupt (trigger 0). Diff hunks no requirement explains are Must Fix findings. Record the user's decision on any dropped requirement as Declined with `decided by: user`.
- Only post-merge validation items → note them for the final report and go to **SIMPLIFY**.
- Clean → go to **SIMPLIFY**.

### SIMPLIFY

**Prerequisite:** You may only enter this state from VERIFY with no gaps. If you just came from FIX, you are in the wrong state: go to REVIEW instead.

Run `/pr:simplify` as a finishing pass (naming, duplication, dead code, unnecessary complexity). Tell it three things: run only the tests for the affected modules, because the full suite runs next; don't ask about held items, but skip them and list each with its reason, which you record as Declined in the manifest; and here is the manifest's requirements checklist, so it never proposes removing or weakening code or tests that implement or cover a listed requirement. Merging duplicates is fine as long as every requirement stays covered by what remains, and a test the ticket asks for by name can't be folded into a generic one.

→ Go to **FINAL_REVIEW**

### FINAL_REVIEW

The whole PR got a full panel in round 1 and every later change got a delta review, so what no reviewer has seen yet is how the fixes from different rounds and the simplify commit interact. Review exactly that, independently (never review in place yourself; the session that wrote the fixes is the weakest reviewer of them).

In one message, start the repo's full test suite in the background on HEAD (`run_in_background`) and run `/pr:review --since <Round 1 reviewed sha>` with `skip ponytail`: a cumulative delta covering every fix and the simplify commit, with Code Quality and Codex, plus Security & Performance if any round fixed a Security, Performance or Reliability finding. Both are read-only, so they don't interfere.

Run the full panel (no Ponytail) instead when any of these is true: the cumulative diff exceeds 300 changed lines, `Round 1 risk` is High or Critical, or the PR touches something sensitive (money movement, migrations, auth, data deletion).

- **Clean review and the suite passes** → record `Full suite passed at: <sha>` and go to **DONE**.
- **Findings in lines the simplify commit changed, or a suite failure it caused** → **STOP**. Alert the user and halt. The simplify pass should only make non-functional changes, so if it introduced problems that needs manual investigation. Do not loop back into fixes.
- **Findings elsewhere** → treat them as a new TRIAGE and go to **PLAN**.

### DONE

Print a final report in plain text: rounds run, what was fixed and declined, which rounds were auto-approved and what each changed, items simplify held, and post-merge validation items. The user was away, so this is how they catch up.

Then write a brief passage (1-3 sentences) in the voice of literary fiction or genre fiction: an artisan, crafter, or creator admiring their finished work. Vary the craft wildly: a blacksmith, watchmaker, armorer, cartographer, luthier, glassblower, alchemist, wizard, shipwright, telescope-grinder, woodworker, chemist, perfumer, anything. Sci-fi and fantasy are both fair game. Evocative, sensory, a little overwrought. Different craft and tone every time. Do not reference git, PRs, code, or software; stay fully in the metaphor. Render the passage in italics inside a quote block. After the quote block, on its own line outside it, write: "And with that, the PR is tempered." Then, if `~/.agents/local/references/pr-temper.md` exists, follow it for what comes next. When temper runs as one stage of a larger flow and nothing needs the user (no interrupt, no open Blocking finding), the DONE report isn't a stopping point: start the next stage in the same turn instead of announcing it.
