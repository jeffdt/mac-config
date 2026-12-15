---
name: codex-review
version: 1.4.2
description: "Use when the user asks for a Codex review, a Codex simplification pass, a second opinion from Codex on a branch diff, or to have Codex judge a finding or a proposed fix against the ticket's requirements (\"have codex judge this\"), or when a Codex call fails with exit 137 or \"Killed: 9\". Runs the Codex companion in the foreground with the brief in a file, because long inline prompts get SIGKILLed."
---

# Codex review

Run a read-only Codex review of a branch diff by passing the brief as a file.

## Why a file

`codex-companion.mjs task "<prompt>"` is killed instantly (exit 137, no output) when the prompt is a single command-line argument of about 1,000 characters or more. Content does not matter. The `codex:codex-rescue` agent always builds the command that way, so a brief of normal size fails there. `--prompt-file` keeps the text off the command line and works.

Last verified 2026-12-14 with codex-cli 0.177.4 and the openai-codex plugin 1.0.6 (a 1,338 character inline prompt still exited 137). The cause of the kill was not found. If a newer version is installed, test a 1,200 character inline prompt once before trusting this workaround.

## Steps

1. Write the brief to a file in the session scratchpad (template below).
2. Run it in the foreground from the repo or worktree being reviewed. A review takes about two minutes, so set the Bash timeout to 600000 and redirect output to a file:

   ```
   cd <worktree> && node "$(ls -d ~/.claude/plugins/cache/openai-codex/codex/*/ | tail -1)scripts/codex-companion.mjs" task --prompt-file <brief-file> > <out-file> 2>&1
   ```

3. Read the tail of `<out-file>` for the result. Progress lines start with `[codex]`.
4. If the run fails with "refresh token was revoked", Codex needs `codex login`, which the user runs. Many runs in quick succession probably caused that once, so run at most 3 at a time. Parallel runs used to be killed (exit 137); two started together both finished on 2026-12-14. If one is killed, run the rest one at a time.

## Brief template

```
<task>
READ-ONLY simplicity review of a branch diff. Do not edit, commit, or push anything.
Worktree: <path>, branch <branch>.
Diff command: git -C <path> diff origin/main...HEAD (do NOT use local main, it may be stale).
What the change does: <2-4 sentences, with production and test line counts>.
Properties that must survive: <behaviors that must not change>. Simpler implementations welcome; removal is not.
Hunt for: logic that collapses; helpers duplicating something already in the codebase (grep for existing ones); the same behavior tested at more than one layer; tests that could be parametrized or folded; test helpers duplicating existing fixtures.
</task>
<structured_output_contract>
Return a ranked list, biggest savings first: file:line, the change, estimated lines saved (production and tests separately), risk.
</structured_output_contract>
<grounding_rules>Anchor every claim to code you read.</grounding_rules>
```

Adapt the "Hunt for" line for other review types. Report Codex's findings as received, and say if the run failed instead of substituting another reviewer silently.

## Judge a decision

Not a diff review: Codex adjudicates one decision, such as a review finding and how to handle it, against three inputs. Use it when the user asks to have Codex judge a finding, a proposed fix or a recommendation. Same steps as above, with this brief. When Codex itself was the only reviewer that raised the finding, drop question 1 and say the finding was confirmed separately, so Codex doesn't grade its own finding; it still judges the fix.

- **The finding,** verbatim, with its location.
- **Every option,** not only the favorite, each with its rationale, so Codex can pick one or propose another.
- **The ticket,** for Codex to read in full itself: give its ID and tell Codex to fetch the description, every comment and the linked tickets through its MCP tools. Don't pick the lines you think matter or mark the ones you relied on: Codex should find the relevant requirements itself, including any you missed. When Codex has no tracker access, or for a spec file, paste the whole text verbatim instead.

```
<task>
READ-ONLY. Judge one decision. Do not edit, commit, or push anything.
Worktree: <path>, branch <branch>.
Finding (verbatim): <text, file:line>
Options: A) <fix and rationale> B) <alternative and rationale> ...
Ticket: <ticket id>. Fetch it yourself with your tracker MCP tools: description, every comment, linked tickets. If that fails, say so and stop. (Or, without tracker access: the full text, verbatim.)
Answer:
1. Is the finding real? Name the concrete path.
2. What does the current or legacy behavior actually do on that path?
3. Which ticket text bears on this, and does it require, forbid, or leave it open? Name any requirement the options don't account for.
4. Is the proposed fix correct? Edge cases? Is there a simpler fix?
5. Verdict (A, B or other) and the one strongest reason.
</task>
<structured_output_contract>
Under 500 words. Each claim names its source of truth: code path (file:line), behavior, or requirement text. Mark inferences as inferences, and say where an option's stated rationale is wrong.
</structured_output_contract>
<grounding_rules>Anchor every claim to code you read or text quoted above.</grounding_rules>
```
