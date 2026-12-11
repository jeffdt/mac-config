---
name: distill
version: 1.0.2
description: "Use when the user runs /distill or asks to distill this session, capture what we learned, encode these findings, or save the gotchas, dead ends, tips or shortcuts from this session so future sessions use them automatically. Usually run at the end of a long session. Accepts an optional focus hint (\"/distill the mirrord setup\"). Generic wind-down language (\"wrap up\", \"summarize what we did\") is NOT enough on its own. Also use when a workflow step says to run /distill."
---

# Distill

Comb this session for what a future session should know, and encode it where future sessions pick it up automatically: mostly skills, sometimes a slash command, hook, repo doc or memory. Not a session summary or decision log.

**Default outcome is little or nothing.** Padding skills with trivia makes every future session worse. "Nothing worth encoding" in one line is a successful run.

Run in the main session. Do not delegate to a subagent: the live context and the approval loop are here.

## 1. Scope

`$ARGUMENTS` is an optional focus hint. Distill only what bears on it.

No hint, and the session covered several unrelated threads: ask which to distill in one question, listing the threads in a line each. One thread, or the user says "all": proceed.

## 2. Read the whole session

Compaction drops the early detail (the "tried X, failed because Y" lines) that matters most. Read the condensed on-disk transcript:

```bash
~/.agents/scripts/distill-transcript > <scratchpad>/distill-transcript.txt
```

Read the file in chunks if it is large. It lists user messages, assistant text and thinking, tool calls, results (trimmed) and errors (full), with `=== COMPACTED: ... ===` at compaction points. `--max-result N` widens trimmed results.

Exit 2 means no transcript was found (Pi, or an unknown session id): work from context and say the early session may be summarized.

## 3. Mine

Look for:

- **User corrections** revealing a stable fact or preference. Strongest signal.
- **Undone actions**: a file created then deleted, a change reverted, work done by hand that a script, target or skill already does.
- **Trial and error** that ended at a fixed answer: a required flag, the right command, a format quirk. Not typos or flukes.
- **Dead ends** worth warning about: an approach that looked right and cost real time before failing.
- **Repeated hunting** for something with one well-known answer.
- **Misleading guidance**: a skill, doc, or instruction that said something wrong or stale and the session acted on it.
- **Time savers**: a technique, tool, or shortcut that worked notably well and would apply again.

## 4. Filter hard

Keep a finding only if all hold:

1. **Durable**: a different future session doing different work would hit it.
2. **Worth it**: it cost real effort (a correction, a revert, several failed attempts) or saved real effort.
3. **Non-obvious**: the wrong move looked reasonable. "Function X lives in file Y" fails; a search finds it.
4. **Not already recorded**: re-read the candidate target from disk (not from earlier context) and drop anything it already says correctly.

If nothing survives, say so in one line and stop.

## 5. Route

Pick one home per finding, first match wins:

1. **Edit an existing skill** whose trigger covers the situation. Sources live in `~/.agents/skills/` (and `local/skills/`); never edit generated targets under `~/.claude/`. A misleading skill gets its wrong content corrected or deleted, not a contradicting note added.
2. **New skill** when no skill covers it and the knowledge is a reusable procedure or body of gotchas. `local/skills/<name>/` if tied to this machine or employer, else `skills/<name>/`. Follow `~/.agents/AGENTS.md` for frontmatter (quoted `description` written as trigger phrases).
3. **Slash command** when it is an action the user will invoke by hand: `workflows/<name>.md` if it only wraps a skill, else `commands/<path>.md`.
4. **Hook** when the rule must be enforced, not just known (a command that must never run, a check that must always happen): `~/.agents/plugins/jeff-hooks`.
5. **Repo doc** for a fact about one repo: that repo's `AGENTS.md` (if its `CLAUDE.md` is just `@AGENTS.md`, target `AGENTS.md`); a project-wide fact goes in the project's `CLAUDE.md`. Same rule: fix the misleading line, don't add a contradicting one. Project maps (`project-map.md`, `map/*`) keep `/project:map`'s rules; if one is broadly stale, recommend re-running `/project:map <area>` instead.
6. **Memory** for how the user likes to collaborate, per the memory instructions in the system prompt.

Never:

- Edit specs, plans, session prompts, or other records of past work. If one misled the session, name it and put the correct fact in a living doc.
- Edit third-party plugin skills or MCP servers. Name the culprit as a follow-up instead.
- Edit project docs outside this session's write scope (e.g. an implementation session spawned by a coordinator). Hand those to the `/handoff:debrief` Gotchas section.

## 6. Present, approve, apply

For each finding show:

- one line on what happened in the session
- the target path and why it is the right home
- the diff (corrections and deletions first; additions terse and in the file's voice)

Ask for approval; individual or batch is the user's call. Touch nothing before approval. Apply with Edit/Write, bump `version` on any edited skill, and if anything under `~/.agents` changed run `agents-publish --check`; the LaunchAgent publishes it within seconds, so confirm the generated copy rather than publishing by hand.
