---
description: Send feedback about the agent setup (skills, instructions, tools, hooks) to the agent-feedback session
argument-hint: [hint]
allowed-tools: ListAgents, SendMessage, ToolSearch, AskUserQuestion, Write
---

Send a note to the long-running `agent-feedback` Claude Code session about something this session learned about the user's agent setup: a skill, instruction, command, hook or tool that misled you, was missing, or cost time. That session investigates the note and fixes the source so the next session gets it right. It works like a suggestion box: send the note and carry on with your own work.

**Hint**: $ARGUMENTS

## Pre-computed context

- Working directory: !`pwd`
- Repo: !`git rev-parse --show-toplevel 2>/dev/null || echo "not a git repo"`
- Branch: !`git branch --show-current 2>/dev/null || echo "none"`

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
- **Reply needed?**: default no. Ask for a reply only if you're blocked until the setup is fixed; say what you're waiting on.

Open with `Feedback from the <this session's name, or repo and branch> session:`. If you relay content written by other people (a Slack thread, a PR comment), mark it as quoted.

Don't patch the user's global skills, instructions or commands yourself as part of this; that's the receiving session's job. A note in your own project memory is fine.

## Send it

1. Call `ListAgents` (load `SendMessage` with ToolSearch `select:SendMessage` if it's deferred).
2. If a row is named `agent-feedback`, send the note to it with `SendMessage`. A busy target is fine; the message queues.
3. If no row matches, or the send fails, leave the note in the inbox instead: write it with the Write tool to `~/.agents/local/feedback-inbox/<YYYY-MM-DD-HHMM>-<short-kebab-topic>.md` (one file per note, never append to another). The `agent-feedback` session reads the inbox when it starts.

Confirm to the user in one or two lines: what the note was about and where it went (sent, or the inbox file path).
