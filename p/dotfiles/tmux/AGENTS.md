# AGENTS.md

This project manages Jeff's tmux setup and related terminal workflow configuration.

It is the home for:

- tmux configuration and defaults
- status line configuration and styling
- keyboard shortcuts and keybinding experiments
- customization of panes, windows, sessions, and workflows
- notes and examples for learning tmux more deeply

## rolomux

Jeff's tmux workflow and `rolomux` go hand in hand. rolomux is his own Rust TUI session picker (source in `~/code/rolomux`, its `README.md` and `AGENTS.md` are the reference; installed via `brew install jeffdt/tap/rolomux`), and he uses essentially all of its features heavily. Treat it as part of the tmux setup, not an add-on: any change to session, window, or pane navigation, naming, or status line should be checked against how rolomux behaves.

What it does:

- Popup picker (`prefix s`) that sorts sessions into persistent, color-coded groups (new sessions land in an `INBOX` group), with reordering via `Shift-J`/`Shift-K` that can cross group and session boundaries, jump numbers (`1`-`9`, `M-1`-`M-9`), rename, kill, break a window out into a new session (`b`), and fuzzy search (`/`).
- Expandable window trees per session, to jump straight to a window.
- Dormant sessions/windows (`d`) and focus mode (`f`) that hides them; dormant windows are struck through in the status line via `~/.config/rolomux/config.toml` (see `DORMANT_STRIKE` in `~/.tmux.conf`).
- Session hopping without the UI: `rolomux --next`/`--prev`, bound to `prefix j`/`k` in `~/.tmux.conf`.
- Agent view (`prefix a`, `rolomux --agents`): every CLI agent pane (Claude Code, via hooks setting `@rolomux_agent_*` pane options) grouped by state (blocked, done, working).
- State lives in `~/.config/rolomux/config.toml`; rolomux has no background process.

When suggesting keybindings or workflows, prefer ones that fit this model (session groups, naming at creation time, dormant/focus) and avoid duplicating what rolomux already does.

When making changes here, prefer clear, practical configuration that supports day-to-day use. Keep notes useful for future reference, especially when documenting shortcuts, workflow patterns, or lessons learned.

Before making tmux recommendations or configuration changes, start by reading Jeff's current `~/.tmux.conf` so suggestions fit the existing setup, bindings, plugins, and style choices instead of relying on generic tmux defaults. If the task involves keybindings, prefix behavior, copy mode, pane or window navigation, or unexpected key behavior, also inspect active tmux bindings with targeted `tmux list-keys` calls for the relevant key tables. Do not rely on generic tmux defaults when Jeff's config or active tmux state could affect the answer.

When choosing colors for styling (status line, pane borders, or any other tmux element), always use named ANSI colors (`black`, `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, `white`, and their `bright*` variants) rather than fixed 256-color palette values (e.g. `colour238`). Named ANSI colors resolve against Jeff's terminal's configured theme, while `colourNNN` values are fixed RGB entries that ignore it. Prefer this even when a `colourNNN` value seems like a closer visual match.

Once Jeff confirms the direction for a tmux config change, make the change directly in `~/.tmux.conf` rather than only telling him what to edit. Validate or reload the config when practical, and summarize the exact change made.

When Jeff agrees to adding a tmux plugin managed by TPM, update `~/.tmux.conf`, run TPM's install script (`~/.tmux/plugins/tpm/bin/install_plugins`) when available, reload tmux, and summarize the installed plugin. If TPM is missing or the install fails, explain the blocker and ask for guidance.

When a tmux configuration session appears complete, ask whether Jeff wants to back up the change to the dotfiles bare repo (`~/.tmux.conf` is tracked there). Do not run the backup commit or push until Jeff confirms. This directory sits under `~/p/dotfiles/`, so the `/dotfiles-sync` command and general sync guidance in `~/p/dotfiles/AGENTS.md` are already inherited here — for the underlying bare-repo mechanics, safety rules, and branch model, see `~/.dotfiles/AGENTS.md`, the canonical home for that.
