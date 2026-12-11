---
name: codex-review
version: 1.0.0
description: "Use when the user asks for a Codex review, a Codex simplification pass, or a second opinion from Codex on a branch diff, or when a Codex call fails with exit 137 or \"Killed: 9\". Runs the Codex companion in the foreground with the brief in a file, because long inline prompts get SIGKILLed."
---

# Codex review

Run a read-only Codex review of a branch diff by passing the brief as a file.

## Why a file

`codex-companion.mjs task "<prompt>"` is killed instantly (exit 137, no output) when the prompt is a single command-line argument of about 1,000 characters or more. Content does not matter. The `codex:codex-rescue` agent always builds the command that way, so a brief of normal size fails there. `--prompt-file` keeps the text off the command line and works.

Last verified 2026-11-24 with codex-cli 0.171.0 and the openai-codex plugin 1.0.6. The cause of the kill was not found. If a newer version is installed, test a 1,200 character inline prompt once before trusting this workaround.

## Steps

1. Write the brief to a file in the session scratchpad (template below).
2. Run it in the foreground from the repo or worktree being reviewed. A review takes about two minutes, so set the Bash timeout to 600000 and redirect output to a file:

   ```
   cd <worktree> && node "$(ls -d ~/.claude/plugins/cache/openai-codex/codex/*/ | tail -1)scripts/codex-companion.mjs" task --prompt-file <brief-file> > <out-file> 2>&1
   ```

3. Read the tail of `<out-file>` for the result. Progress lines start with `[codex]`.
4. If the run fails with "refresh token was revoked", Codex needs `codex login`, which the user runs. Do not start many Codex runs in quick succession; that probably caused the revocation once.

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
