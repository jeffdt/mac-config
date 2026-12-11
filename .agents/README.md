# Agent resources

This directory is the canonical source for global agent resources that are shared across harnesses.

Edit files here, then run:

```bash
agents-publish
```

The publisher validates sources, writes target files atomically, and records generated files in `.publish-manifest.json` so stale generated files can be pruned safely. A user LaunchAgent (`~/Library/LaunchAgents/com.jeff.agents-publish.plist`, rendered from `~/.config/launchd/com.jeff.agents-publish.plist.template` by `dotfiles-bootstrap-launchd`) runs the publisher on login and whenever source directories change.

## Canonical sources

- `skills/`: Agent Skills standard skills. Pi reads this directory directly, and the publisher also renders Claude copies.
- `workflows/`: Canonical manual workflow aliases. The publisher renders each one as a Claude slash command and a small Codex skill wrapper; the wrapper delegates to the named core skill.

For a generated workflow, use the Claude command named by `claude_command` (for example `/pr:draft`) or the Codex skill name (for example `$pr-draft`).
- `commands/`: Hand-written Claude slash commands, copied verbatim to `~/.claude/commands/`. A command path may not collide with a workflow's `claude_command`.
- `agents/`: Source agent prompts. The publisher renders Claude agents and Pi subagents from these files.
- `agent-prompts/`: Shared prompt fragments used by agents.
- `scripts/`: Shared helper scripts used by skills and agents.
- `instructions/`: Global instruction sources. `AGENTS.md` is shared by every harness; `claude.md`, `pi.md` and `codex.md` are optional per-harness add-ons appended to it. Machine-local instructions live in `local/instructions/AGENTS.md` and publish to `~/.claude/CLAUDE.local.md`.
- `local/`: git-ignored, machine- or employer-specific `skills/`, `commands/`, `agents/`, `scripts/` and `instructions/`, published beside their shared twins.

## Generated targets

- `~/.claude/skills/`
- `~/.claude/commands/` (from `commands/` and `workflows/`)
- `~/.claude/agents/`
- `~/.claude/agent-prompts/`
- `~/.claude/scripts/`
- `~/.pi/agent/agents/generated/`
- `~/.claude/CLAUDE.md`, `~/.pi/agent/AGENTS.md`, `~/.codex/AGENTS.md` (built from `instructions/`)
- `~/.claude/CLAUDE.local.md` (from `local/instructions/AGENTS.md`, when present)

Do not edit generated target files directly. They will be overwritten by the next publish.

## Commands

```bash
agents-publish --check     # validate canonical sources
agents-publish --dry-run   # show publish counts without writing
agents-publish             # publish to Claude and Pi
```

## LaunchAgent

```bash
launchctl print gui/$(id -u)/com.jeff.agents-publish
launchctl kickstart -k gui/$(id -u)/com.jeff.agents-publish
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.jeff.agents-publish.plist
```

Logs live at:

- `~/.agents/.publish.launchd.log`
- `~/.agents/.publish.launchd.err`
