# Portable shell configuration
# This file sources common configs, then machine-specific local.zsh if it exists

export PATH="$HOME/.local/bin:$PATH"
export EDITOR="zed --wait"

SHELL_DIR="${0:a:h}"

# Completions (tp and wt register theirs, so this must run before they init).
# Full audit and dump rebuild at most once a day; -C reuses the cached dump otherwise.
if (( ! $+functions[compdef] )); then
  autoload -Uz compinit
  if [[ -n "$HOME/.zcompdump"(#qN.mh+24) ]]; then compinit; else compinit -C; fi
fi

# Source a tool's init script from a cache. The cache file is keyed on the binary's resolved
# path (versioned under Brew's Cellar) and is also rebuilt when the binary is newer, which
# covers in-place installs and bottles that keep old build timestamps.
# Usage: _cached_init <binary> <init command...>
_cached_init() {
  local bin
  bin=$(command -v "$1") || return 0
  shift
  local resolved=${bin:A}
  local dir="$HOME/.cache/zsh"
  local cache="$dir/${bin:t}--${resolved//[^A-Za-z0-9]/_}.zsh"
  if [[ ! -s "$cache" || "$resolved" -nt "$cache" ]]; then
    mkdir -p "$dir"
    rm -f "$dir/${bin:t}"--*.zsh
    command "$@" >| "$cache" 2>/dev/null || { rm -f "$cache"; return 1; }
  fi
  source "$cache"
}

# Dotfiles management (bare git repo pattern)
alias config='/usr/bin/git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

# Common configs
for f in "$SHELL_DIR"/common/*.zsh; do
  source "$f"
done

# Starship prompt (the plain init only prints a stub that re-runs the full init on every shell)
_cached_init starship starship init zsh --print-full-init

# tp (teleport), directory portals
_cached_init tp-core tp-core --init zsh

# wt (worktrunk), worktree manager shell integration
_cached_init wt wt config shell init zsh

# Machine-specific config (not tracked in git). A local.zsh takes over entirely
# (it is responsible for sourcing local/); otherwise local/*.zsh load alphabetically.
if [[ -f "$SHELL_DIR/local.zsh" ]]; then
  source "$SHELL_DIR/local.zsh"
else
  for f in "$SHELL_DIR"/local/*.zsh(N); do
    source "$f"
  done
fi
