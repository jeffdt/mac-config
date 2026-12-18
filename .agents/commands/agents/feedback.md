---
description: Send feedback about the agent setup (skills, instructions, tools, hooks) to the feedback desk
argument-hint: [hint]
allowed-tools: AskUserQuestion, Write
---

Leave a note for the feedback desk (a long-running Claude Code session started with `/agents:feedback-desk`) about something this session learned about the user's agent setup: a skill, instruction, command, hook or tool that misled you, was missing, or cost time. The desk picks up the note, investigates it and fixes the source so the next session gets it right. It works like a suggestion box: send the note and carry on with your own work.

Send a note only because the user asked for this one: they ran this command or asked for feedback in their latest message, or said yes when you offered. An earlier request doesn't cover a later note; follow-ups and addenda need their own ask. When you notice something else worth sending, offer it in one line at the end of a reply instead.

**Hint**: $ARGUMENTS

## Pre-computed context

- Working directory: !`pwd`
- Repo: !`git rev-parse --show-toplevel 2>/dev/null || echo "not a git repo"`
- Branch: !`git branch --show-current 2>/dev/null || echo "none"`
- Transcript (newest in this directory; check it is this session's): !`ls -t ~/.claude/projects/$(pwd | tr '/.' '--')/*.jsonl 2>/dev/null | head -1`
- tmux: !`tmux display-message -p -t "$TMUX_PANE" '#S:#W' 2>/dev/null || echo "not in tmux"`

## Pick the discovery

**With a hint:** treat it as a fuzzy pointer to the moment it names (a tool, a skill, a topic, a phrase the user used). Build the note around that moment. If it matches nothing in the conversation, say so and fall through to the no-hint flow.

**Without a hint**, scan the conversation for the moments most likely worth passing on, in this order:

1. The user corrected you, or asked "are you sure you can't...", and they were right.
2. You told the user something was impossible, or handed them a manual step, and later found a way.
3. A skill, instruction or memory said something wrong, stale or contradictory, or a skill you needed didn't exist or didn't trigger.
4. A tool's name, schema or error misled you, or a route was blocked and you only found the working one late.
5. Repeated retries or a long detour that a line in a skill would have prevented.

One clear candidate: use it. Two to four: ask the user which to send with AskUserQuestion (multi-select is fine; each one becomes its own note). None: ask the user what they want to pass on.

## Write the note

Plain text, terse, written for a peer that hasn't seen this conversation. Include:

- **What happened**: the concrete situation and what you did, with identifiers that let it check (repo, PR URL, Slack link, file paths, tool names, the exact error).
- **What went wrong and why**: what you believed and which skill, instruction, tool description or missing guidance led you there. Say what you checked and what you didn't.
- **What works**: the correct fact or route, if you found it.
- **Ideas for a fix**: where you think the change belongs, framed as ideas, not prescriptions. The receiving session decides where it goes.
- **Reply needed?**: default no. Ask for a reply only if you're blocked until the setup is fixed; say what you're waiting on. The desk replies with `SendMessage` to the session named in your opening line.

Open with `Feedback from the <this session's name, or repo and branch> session:`. On the next line put `Transcript: <path> (session id <id>, tmux <session:window>)` from the context above, so the desk can read how it actually went. If you relay content written by other people (a Slack thread, a PR comment), mark it as quoted.

Don't patch the user's global skills, instructions or commands yourself as part of this; that's the receiving session's job. A note in your own project memory is fine.

## Send it

Write the note with the Write tool to `~/.agents/local/feedback-inbox/<YYYY-MM-DD-HHMM>-<short-kebab-topic>.md`, one file per note, never appended to another. The desk watches that folder and picks the note up within a few minutes, or when it next starts.

Once sent, a note is never edited: the desk may already have read or cleared it, and it only notices new file names. To add to it (the user clarified, you learned more), write a new file named `<original name>-addendum.md` (`-addendum-2.md` and so on for more) that opens with `Addendum to <original file name>:` and holds only what's new.

Confirm to the user in one line: what the note was about and the inbox file path.
