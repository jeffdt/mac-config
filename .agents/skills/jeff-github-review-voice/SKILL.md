---
name: jeff-github-review-voice
version: 5
description: "Use when the user asks to draft an inline GitHub PR review comment or feedback for a specific review finding, when a review needs its comment drafts written, or when the user asks to learn from their edits to review comments. Writes the short comment Jeff would post. Do not use for general writing, Slack messages, or PR descriptions."
---

# GitHub Review Voice

Write the comment Jeff would post after his own trimming passes: short, specific, with the recommendation up front and the decision left to the author. Samples are in `~/.agents/local/references/jeff-github-review-voice.md` (machine-local, never backed up, because they quote real work code); read them before drafting, they carry more than these rules do. If the file is missing, say so and draft from the rules alone.

## Shape

- One finding, one ask. Pick the single fix you would choose and drop the alternatives.
- One or two sentences, roughly 25 to 45 words. The ask names the exact change (`rename it to submit_unanswered`, `use named arguments`), either first or after the observation.
- Back the ask with one piece of local evidence: a name the code already uses, what a test still passes on, what a staging run showed. Skip general arguments, restating the diff, justifications for what stays unchanged, and references to future tickets.
- Name code in backticks. Use a suggestion block only for a small edit that applies as is.

## Tone

- Phrase the ask as a question or a "should we" so the author decides: "we should probably log X before Y", "can we use named arguments here?", "what do you think about renaming this to Z?", "should we give the input save its own shorter lock wait?". Never command ("change this", "please fix").
- When the intent is truly unknown, ask plainly: "Is that intended?" Turn any claim you are unsure of into that kind of question instead of asserting it.
- Hedge only where it is real, and attach the proof: "I think nothing tests this right now: swapping `engine` for `command.pinned` still passes."
- No praise padding, greetings, headers, emojis, self-deprecation, or "not a blocker".

## Prefix

- Start with `Nit:` on anything non-blocking, including real findings the author can reasonably decide on. It tells the author the call is theirs.
- Plain questions about intent or tracking ("Do we have a ticket for this?") don't need it.
- For a blocking comment, drop the prefix, keep the same shape, and say plainly what has to change before merge. There is no blocking sample yet, so tell the user this phrasing is untested.

## Cut pass

Before returning a draft, do what the user usually does by hand:

1. Write the first version.
2. Delete every sentence that does not change what the author will do.
3. If it still offers two fixes, keep one. If it carries two reasons, keep the stronger.
4. Read it aloud. Rewrite anything that sounds like a review template.
5. Confirm it still names the real concern and the exact change.

## Invocation

- Standalone request: turn the user's point into a comment, copy the final to the clipboard with `pbcopy`, and show it. On revision, update and re-copy.
- From a review: write each finding's "Comment draft" this way, then ask "Want to edit any of these before they go into the pending review?" Never post anything; pending-review handling is in `github-pr-routing`.

## Refine mode

Run when the user asks to learn from their edits to review comments, or after they submit a review.

1. Read the review file `~/.cache/pr-reviews/<repo>-<n>.md` for the drafts. Reports are kept 30 days.
2. Fetch the user's submitted inline comments on the PR with `pull_request_read` (`get_review_comments`), keeping the user's own comments.
3. Pair each draft with the submitted comment by file and line. A comment posted unchanged counts as a pass.
4. Show the deltas briefly: what was cut, reworded, or turned into a question.
5. Propose changes and wait for approval: swap the strongest new pairs into the samples file (keep about 12, newest first), and add or adjust a rule only when 3 or more pairs show the same edit. One edit is a preference for that PR, not a rule.
6. Edit only the sources in `~/.agents`.
