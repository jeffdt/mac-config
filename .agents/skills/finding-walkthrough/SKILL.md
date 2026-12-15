---
name: finding-walkthrough
version: 1.1.0
description: "Use to walk the user through suggested changes one at a time so they can make a decision on each: review findings, bot comments (review bots, Codex), human reviewer comments, an internal review of their own PR, or a Claude e2e test report. Triggers: \"walk me through these\", \"one by one\", \"break it down\", \"deep dive\", \"I don't understand these questions\", \"explain the tradeoff\", or a calling flow (reviewing-prs, /pr:temper, /pr:feedback) that hands findings to the user for a decision. Works for the user's own PR (the outcome is a fix) and someone else's (the outcome is a comment)."
---

# Finding Walkthrough

Bring suggested changes to the user one at a time, each in a short card they can decide on in a single reply. Use it whenever findings need a human decision, whatever produced them: a review panel, a review bot, Codex, a human reviewer, or an e2e run.

## Whose PR decides the outcome

- **The user's PR:** the outcome is a **fix**, or a decision not to fix. When the finding came from a thread (bot or human), add a short reply for that thread.
- **Someone else's PR:** the author decides whether to fix it, so the outcome is a **comment**. Still describe the fix, because the comment should point at it. Draft the comment with the `jeff-github-review-voice` skill.

Tell them apart with the PR author against `gh api user -q .login`, or from the calling flow.

## The card

One finding per message. Order: whatever blocks merge first, then the rest by impact. Keep each section to a few sentences.

**Finding N of M: <the decision, as a plain question>**

- **The problem.** What goes wrong, in plain words. Name the behavior, not the code change.
- **How it was found.** Which reviewer or thread raised it, and where you confirmed it (`file:line`). Say so when it's inferred and not confirmed.
- **How it happens.** A short numbered story of concrete steps that trigger it, with times or values where they help ("10:00, the user starts an upload. 10:05, the job checks for finished uploads..."). When the options fail in different ways, tell one story per option. Skip this section only when the problem is obvious from one sentence.
- **Impact if we leave it.** Who or what is affected, how often, and how bad. Separate "today" from "once X ships" when they differ.
- **Options.** Usually two or three, the recommended one first and marked. For each option:
  - What it does.
  - **What happens when it's wrong**, if it can be. Comparing the costs of being wrong is often the real decision.
  - **Size and churn:** lines and files, whether those files are already in the PR, whether it changes behavior or a contract, and whether it means another review or CI round. Leave size out when it doesn't affect the choice, and say why.
- **What we'd ship.** On the user's PR: the fix in one or two lines, plus the thread reply if there is one. On someone else's PR: the comment draft, copy-ready.

End with one question that a short reply answers ("A or B?", "Fix it?"). Then stop and wait.

When the user wants a second opinion on a card, offer a Codex judge run (the `codex-review` skill, "Judge a decision"). Then update the card with the verdict, and say plainly where its original reasoning or fix was wrong.

## Writing rules

- No shorthand that needs decoding. "A mistake", "the edge case", "the race" mean nothing until you say what happens.
- Describe each option as a story too when the user asks about the tradeoff. Don't repeat the same abstract summary.
- Drafts for comments and replies stay short: what we decided, the one reason, and a link to any ticket that will finish the job. Linking a ticket in a review-thread reply is fine.
- When the user picks an option with a bare "1" or "A", say which option you took it as in one line, then move on.
- Record each decision where the calling flow keeps them (temper manifest, plan file, review report), so it isn't asked again.
- When the last card is answered, list the decisions in one short block and say what happens next.
