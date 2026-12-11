---
name: verify-against-ticket
version: 1.0.1
description: "Use before opening or readying a PR, and after finishing implementation of a ticket or plan, to vet the branch diff against what the ticket asked for: problem statement, definition of done, acceptance criteria, and requirements added in comments. Also use when the user says 'verify against the ticket', 'did we hit every requirement', 'check the DoD', 'vet the output against the input', 'requirements check', or invokes /pr:verify. Reports gaps and unexplained scope; does not edit code. Not a bug hunt or a simplicity pass."
---

# Verify the branch against the ticket

Checks that the work covers every requirement in the ticket, and that nothing in the diff lacks a requirement. Report only: never edit, commit, or push.

## 1. Resolve the inputs

- **Ticket:** a user-given ID or URL wins. Otherwise use the `/ticket:find` flow (branch name, commits, conversation). If there is no ticket, say so and stop; a plan in `./plans/` or a spec in `./specs/` can stand in if the user points at one.
- **Ticket content:** fetch the issue and all of its comments (`get_issue`, then `list_comments`), plus the parent project or initiative description when one is linked. Open any linked spec or doc. Read images with `extract_images` when a requirement lives in a screenshot.
- **Diff:** the remote default branch three-dot diffed against HEAD (`git diff origin/<default>...HEAD`). For a stacked branch, use the parent branch as the base, as `simplify-branch` does. Include uncommitted changes if the tree is dirty.

## 2. Build the requirement checklist

Number every discrete requirement. Sources, in this order:

1. Problem statement: each problem or symptom the ticket says must go away.
2. Definition of Done and acceptance criteria: one item per bullet; split compound bullets.
3. Requirements added or changed in comments. A later comment overrides the description; note the override.
4. Constraints and out-of-scope notes ("don't touch X", "follow-up in PROJ-...").

Keep wording close to the ticket's. Don't invent requirements, and don't drop vague ones: list them and mark them vague.

## 3. Check each requirement against the diff

Dispatch one read-only subagent (`general-purpose`) with only the checklist, the ticket text and the diff command. Don't pass your own implementation reasoning; the point is a read that isn't anchored on the author's intent. For a diff under about 40 changed lines, do it inline.

For each item the reviewer returns one status with evidence:

- **Covered:** `file:line` of the change and the test that exercises it. A requirement with behavior but no test is **Covered, untested**.
- **Partial:** what is there and what is missing.
- **Missing:** nothing in the diff addresses it.
- **Not verifiable from code:** needs staging or prod evidence (a latency drop, a metric, "confirm in prod"). Don't mark these covered. List them as post-merge validation.

## 4. Check the other direction

Group diff hunks that no requirement explains (excluding tests for covered items, generated files and formatting). For each: scope creep to cut, a prerequisite the ticket missed (say which requirement it serves), or an incidental fix worth a line in the PR description.

## 5. Report

Output a table: `#`, requirement (short), status, evidence. Then three short lists: gaps (Partial and Missing, with a suggested fix for each), unexplained diff, and post-merge validation items. End with a one-line verdict: ready, or N gaps to close first.

Ask the user (AskUserQuestion) only when a requirement is ambiguous enough that the status depends on the reading. Otherwise hand back the report and let them decide what to fix.

When called from `create-pr` or `pr:temper`, fix nothing here: return the report to the caller. Gaps that need code go through the caller's normal fix path, and a requirement the user decides to drop gets a one-line note in the PR description.

## Proactive use

Offer this in one line when you've just finished implementing a ticket and are about to simplify, commit-and-push, or open a PR. Run it before `/pr:simplify`, so simplify can't trim something a requirement needs, and once more after simplify if the simplify pass changed behavior.
