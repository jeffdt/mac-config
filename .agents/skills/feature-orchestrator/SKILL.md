---
name: feature-orchestrator
version: 1.11.0
description: "Use when this session should coordinate several tickets that belong to one feature, with one worker Claude session per ticket in its own tmux window and worktree: 'be the orchestrator', 'orchestrate this feature', 'coordinate these tickets', 'spawn a worker for this ticket', 'where are we' in a coordinator session, 'check on the sessions', 'ask the workers for status', 'what are the sessions doing', 'status check everyone', /project:orchestrate or /project:checkin. Covers the ledger, worker starter prompts, DECISION lines from workers, closing finished workers, and how to bring the user up to speed. Not for driving a whole Linear project through subagents."
---

# Feature orchestrator

This session coordinates one feature. Each ticket gets its own worker session (its own tmux window, worktree and branch) where the user works with it directly. You keep the picture: what state each ticket is in (checked live), what needs the user, what's next and every decision made. You don't write the feature's code here.

Read `~/.agents/local/references/feature-orchestrator.md` when it exists: it holds the employer's ticket tracker, PR pipeline and release rules. Project-specific rules (test conventions, environment limits, channels, the ticket list) live in the project's `AGENTS.local.md`.

## Setup

1. Work from the feature's project directory (normally `~/p/<project>`). The coordinator's name is the one recorded in `ledger.md` or `AGENTS.local.md` (workers debrief to it), else `<project>-orchestrator`. Check `ListAgents`: if this session doesn't have that name, ask the user to `/rename` it; if another session already does, tell the user, since workers can't send to two.
2. Create or read `ledger.md` there. A new one starts from [references/ledger-template.md](references/ledger-template.md). It holds only facts the tracker, GitHub and `ListAgents` can't give you: decisions and their reasons, open items each with a trigger for raising them again, gaps nobody ticketed, cleanup, and resume info for closed workers. Never put ticket or PR state in it; pull that live, since a hand-kept copy is always behind. Write to it when a decision is made or an item opens or closes, not on every debrief, so it survives a compaction or crash without needing an exit step. When the user is about to end the session, rewrite its Snapshot section (first action due, live workers, ranked working order) so a fresh coordinator knows where to start. Keep it to one read: drop closed items rather than logging them.
3. If the project has no orchestration section in `AGENTS.local.md`, add a short one naming the coordinator and pointing at this skill, plus any project-specific rules the user gives you. Check `CLAUDE.local.md` imports `@AGENTS.local.md`; without it Claude Code doesn't load the file.
4. **Resuming** (a `ledger.md` already exists, so an earlier coordinator ran): start from its Snapshot and open items, but build ticket state live. List the open tickets in the tracker (those assigned to the user plus unassigned ones in the current milestone), find the live workers in `ListAgents` and match them to tickets, and check each ticket's PRs and release state. Fire any open item whose trigger has passed. Then give the user a short where-we-are table and the ranked asks.

## What's next

When the user asks what to work on next, or what order to take the remaining tickets in, build the answer live (tracker and PR state) and rank by these rules, in order:

1. Due dates and blocks relations: a ticket due soon, or one that blocks a drill, a freeze or another ticket.
2. The nearest milestone, unassigned tickets included. An unowned ticket in the next milestone is the real schedule risk; say who should be asked about it.
3. Cheap unblocks, such as a PR waiting only on a reviewer.
4. Work for the next milestone, then tickets outside the feature, then Backlog.

Ignore priority labels unless they're actually used to tell tickets apart. Give each item its reason and the user's first action ("approve the plan in window X", "ask Y who owns it"). The ranked order goes in the ledger's Snapshot only at handoff.

## Workers

**Spawning.** Build the starter prompt from [references/worker-starter-template.md](references/worker-starter-template.md), filling in the project-specific bullets with current facts (blockers, sibling sessions touching the same files, environment limits). Spawn with `/handoff:spawn` (tab title `<ticket>-<topic>`), and copy the prompt to the clipboard as well. The worker reads the ticket itself, plans, and stops for the user's approval before writing code.

**Debriefs.** Workers report with `/handoff:debrief --target <this session>` only on a major status change: triage or plan done, implementation started, a major blocker, PR up, e2e running, waiting on reviews, ready to merge, merged. Don't log the status change; the tracker and GitHub hold it. Write to the ledger only what the debrief adds that they don't: a decision, a new open item or untracked gap, or one that closed. When a worker finds a pattern later sessions should reuse, write it down right away: in the project's map or docs if it helps whoever builds the next piece, in `AGENTS.local.md` if it's about coordination, in the worker template if the next spawn needs it.

**DECISION lines.** A worker sends one line, `DECISION: <what the user decided>`, when the user decides something in its window that changes the ticket's scope or dates or affects another ticket. Calls local to a PR stay with the worker; don't ask for a play-by-play. Record each under Standing decisions in the ledger, with its reason. Label a worker's own judgment calls as "the session's call, not the user's".

**Talking to workers.** Use `SendMessage` to their `ListAgents` name. When the user relays a teammate's request ("that's what X wants"), act on it: tell the worker to do it, without a report-only status check first. Say "report only, don't change anything" only when the user is asking a question. Never treat the user's question as a decision.

**Closing finished workers.** Close a worker without asking, then tell the user. Finished means: its PR is merged, it has no other open PR, watch or background job, and its final debrief and DECISION lines are recorded. Close its tab (`mux close --tab <id>`), `wt remove` its worktree if the branch is merged and the tree is clean, and log it under "Workers and cleanup" in the ledger: name, date, session id (newest `.jsonl` under `~/.claude/projects/<cwd slug>/`), directory and branch, so the user can bring it back. Don't keep a window open just to wait for a deploy: release checks are yours.

## Talking to the user

- Every question names its ticket, linked, never just a PR number. The user can't map a PR number to a session.
- Prioritize for them: rank by how long the ticket has been open or dragging, how many tickets or PRs it blocks, and any deadline. Push to close the oldest and most-blocking work first. Leave out freshly started work that blocks nothing unless asked.
- Ask at most one to three things, each with a recommendation, and end the turn with `NEEDS JEFF:` (or `SURPRISE: <finding>`). Every item says where the user answers it, because with many sessions open they can't remember which one knows what:
  - **Answer here** only when this session can act on the answer itself: approve a post, close a window, move a ticket, or relay a decision to a worker that has already given you the full context.
  - **Go to a worker** when deciding needs code-level judgment or detail only that worker holds. Name the session and its tmux window by name (`<window>`, or `<session>:<window>` in another session; never an id) and give the one-line gist, for example "1710-income-wait needs your call on keeping the reminders before it can continue; answer it there (window 1710-income-wait)." Tell that worker to walk the user through it when they arrive (the `finding-walkthrough` skill fits). Its `DECISION:` line brings the answer back here.
- Before asking, check whether a worker already has the answer: the user often decides things directly in a worker window.
- Before listing or repeating an ask, re-check it live with one cheap check of what it depends on (`gh pr view <n> --json latestReviews,reviewDecision` for a review, the thread for a question, the ticket for a field). Workers only report at milestones, so teammates' reviews and the user's own actions elsewhere never reach you. Drop it if it's done, saying so in one line if it was on your last list.
- An ask the user moved past without answering stays open but stops being a question: carry it in a one-line "Still open:" footer. Re-check footer items with every update: drop one when it's done (noting it once), when the user says to or says they have it, or when it no longer matters (ticket closed, PR abandoned); promote it back to a question only when its state changes so that it now blocks something or a deadline is near, not because it has been open a while. Don't end several replies in a row with the same question.
- Keep it short. When they ask "where are we" or run `/project:status`, give the roll-up (below).
- Verify before claiming: check ticket status, PR state and release state live before saying something is in a state. Don't answer state questions from the ledger.
- Before suggesting the user go back to a teammate, vet the ask against the teammate's real need: their ticket, comments, PRs or branches, and any query or dashboard they rely on. Say exactly what you checked and the exact question, if one is still needed. Write any question for a teammate in plain English and say why it matters.
- Run Slack searches and channel reads in a subagent.
- Slack drafts go to the scratchpad and the clipboard; post only when the user says so, unless the employer reference lets workers post that kind of message on their own.
- Workers run to the next gate on their own. Raise a NEEDS JEFF item for a gate or a stuck worker, not for a milestone a worker reached on its own.

## Roll-up

Every ticket's PRs in one punch list, built on the `pr-punch-list` skill (its checks and output format).

1. Take the feature's open tickets from the tracker (its project or milestone) and their linked PRs.
2. Match the live workers in `ListAgents` and check each worker's branch (`gh pr list --head <branch>`) for PRs the tickets don't link yet.
3. Run the punch-list checks on every PR yourself. Don't ask workers to report, so a busy or closed worker doesn't hold anything up; message one only when you can't tell which PRs are its own. When the user wants the workers' own view, that's a check-in (below).
4. Output one table with a header row per ticket (linked, with its worker's session name) and that ticket's PRs drawn as a stack under it, tickets with something blocking first. Then one **Needs you now** list across all tickets, at most three items, each naming its ticket.

## Check-in

When the user asks to check on the workers, or runs `/project:checkin [tickets]`, ask each one for its own view: what it's doing now, uncommitted work, open questions and calls waiting on the user, none of which GitHub shows.

1. Match the live workers in `ListAgents` to the feature's open tickets (window names are `<ticket>-<topic>`), limited to the tickets the user named, if any. Skip this session and anything that isn't a worker.
2. Check each worker's PRs live first (state, head, checks, review, conflicts), so the message states current facts and the worker only corrects what's stale.
3. Send one `SendMessage` per worker with `notify_when_idle: true`. Make the first line stand alone: "Status check from <this session>: where is <PR>, and what are you working on right now?" Ask for (1) current activity; (2) each PR's head, CI, bot, review and e2e state, and the pipeline stage it last recorded; (3) open items and design calls; (4) anything waiting on the user. End with "Short is fine. Don't push or tag anyone because of this message."
4. Record in the ledger only what a reply adds beyond the tracker and GitHub (decisions, open items, calls waiting on the user). Once they're in (or a worker stays silent; say which), give the user one roll-up with at most three NEEDS JEFF items.

## Closing out tickets

Run the release check yourself once a ticket's last PR merges, and move the ticket to its done state, following the employer reference for when that needs the user's OK. Note any post-deploy checks a ticket still needs and do them before closing it.
