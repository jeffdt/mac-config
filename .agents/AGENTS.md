# Working in this repo

This is the canonical source for global agent resources shared across harnesses (Claude Code, Pi). See `README.md` for the publish/generated-target model; this file is about conventions for editing sources here.

## Layout

- `local/`: git-ignored sources tied to this machine or the current employer (internal tools, work repos, local checkouts): `local/skills/`, `local/commands/`, `local/agents/`, `local/scripts/` and `local/instructions/AGENTS.md`. Each has the same format as its shared twin and publishes to the same place under the same name; a name that exists in both is a publish error. Local skills are also copied to `~/.codex/skills/` and `~/.pi/agent/skills/`, since those harnesses read `~/.agents/skills/` directly. Put anything that wouldn't carry over to another job or machine here, and keep employer names out of shared sources.
- `local/references/<skill-or-command>.md`: employer- or machine-specific reference for a shared skill or command. The shared one stays generic and names this file by its full `~/.agents/local/...` path with "read it when it exists"; it is read in place, never published. Use this instead of putting work details in a shared skill (see `watch-and-notify`).
- `skills/<name>/SKILL.md`: Agent Skills standard, frontmatter with `name`, `version` (bump on meaningful edits), `description`. Description drives skill-triggering, so write it as trigger phrases and conditions, not a summary.
- `workflows/<name>.md`: Canonical manual workflow aliases. Frontmatter declares the generated Claude command path and the core skill; the body contains portable sequencing instructions.
- `skills/<workflow-name>/SKILL.md`: Generated Codex wrapper for a workflow. Do not edit it; edit `workflows/<workflow-name>.md` and publish. Because the wrapper lands in `skills/`, a workflow can't share a name with a hand-written skill; `agents-publish --check` fails if it does.
- YAML frontmatter: write freeform string values, especially `description`, as double-quoted scalars and escape embedded double quotes as `\"`. An unquoted `: ` starts a YAML mapping and prevents Pi from loading the skill.
- `commands/<path>.md`: Hand-written Claude slash commands, copied verbatim to `~/.claude/commands/<path>.md`. Prefer a `workflows/` entry when the command only wraps a skill.
- `agents/<name>.md`: source agent prompts, published as both Claude agents and Pi subagents.
- `agent-prompts/<agent>/*.md`: shared prompt fragments referenced by an agent (e.g. `agent-prompts/pr-review/`).
- `scripts/`: helper scripts used by skills and agents.
- `instructions/`: global instruction sources. `AGENTS.md` is shared; `claude.md`, `pi.md`, `codex.md` are per-harness add-ons. Published to `~/.claude/CLAUDE.md`, `~/.pi/agent/AGENTS.md` and `~/.codex/AGENTS.md`. `local/instructions/AGENTS.md` (machine-local) publishes to `~/.claude/CLAUDE.local.md`, which the Claude add-on imports. Edit here, never those targets. This is distinct from this repo's root `AGENTS.md`, which is not published.

## Workflow

- A LaunchAgent publishes on login and within seconds of any change under the source folders, so don't run `agents-publish` yourself after an edit; it just collides with the LaunchAgent's run on `.publish.lock`. Instead, run `agents-publish --check` to validate, wait a few seconds, then grep the generated copy to confirm the change landed. Run `agents-publish` by hand only if the copy is still stale.
- Never hand-edit generated targets (`~/.claude/skills/`, `~/.claude/commands/`, `~/.claude/agents/`, `~/.claude/agent-prompts/`, `~/.claude/scripts/`, `~/.pi/agent/agents/generated/`, and the three global instruction files above); the next publish overwrites them.
- Brainstorming specs go in `./specs/`, implementation plans in `./plans/` (both gitignored, not committed).
- This repo has no `.git` of its own. Commit source changes through the `config` shell alias (`git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME`), which tracks files across the whole home directory. Stage exact paths only (e.g. `config add .agents/skills/foo/SKILL.md`) — never `-A` or `.` — since the same work-tree covers unrelated in-progress changes elsewhere in `$HOME`.

## Scope note

This root file only orients sessions working inside this repo. It is not a publish source; global rules live in `instructions/`.
