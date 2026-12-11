#!/usr/bin/env python3
"""Claude Code status line script."""

import json
import os
import re
import subprocess
import sys

# Optional work-only module (gitignored) that surfaces gateway-routed models
try:
    from statusline_routing import routed_model_id
except ImportError:
    routed_model_id = None

# Read JSON input from stdin
data = json.load(sys.stdin)

# Colors (Tomorrow Night palette, matches tmux/starship)
w = "\033[38;2;251;241;199m"  # white
g = "\033[38;2;181;189;104m"  # green
c = "\033[38;2;138;190;183m"  # cyan
d = "\033[38;2;100;100;100m"  # dim gray
red = "\033[38;2;204;102;102m"  # red
y = "\033[38;2;240;198;116m"  # yellow
r = "\033[0m"  # reset

# Base ANSI colors for the model segment, so it tracks the terminal theme
ansi_red = "\033[31m"
ansi_yellow = "\033[33m"
ansi_blue = "\033[34m"
ansi_magenta = "\033[35m"

# Matched as substrings against the model id and display name, first hit wins
MODEL_COLORS = (
    ("opus", ansi_red),
    ("sonnet", ansi_magenta),
    ("haiku", ansi_yellow),
    ("fable", ansi_blue),
)

# Nerd Font icons
icon_dir = "\uf413"  # nf-oct-file_directory
icon_branch = "⌥"  # nf-dev-git_branch
icon_tokens = "\U000f188f"  # nf-md-hand_coin
icon_worktree = "\uf1bb"  # nf-fa-tree
icon_model = "\U000f1719"  # nf-md-robot_outline

# Get directory name, detecting worktrees under {repo}/.worktrees/
cwd = data.get("workspace", {}).get("current_dir", "")
dir_name = os.path.basename(cwd)

# Check if cwd is inside a .worktrees directory
# Pattern: {repo}/.worktrees/{name} or {repo}/.worktrees/{name}/{subdir}
parts_path = cwd.split(os.sep)
if ".worktrees" in parts_path:
    wt_idx = parts_path.index(".worktrees")
    repo_name = parts_path[wt_idx - 1] if wt_idx > 0 else ""
    wt_name = (
        "/".join(parts_path[wt_idx + 1 : wt_idx + 2])
        if wt_idx + 1 < len(parts_path)
        else ""
    )
    if repo_name and wt_name:
        if len(wt_name) > 20:
            wt_name = wt_name[:17] + "..."
        dir_name = f"{repo_name} {y}{icon_worktree} {wt_name}{w}"

if len(dir_name) > 30 and ".worktrees" not in parts_path:
    dir_name = dir_name[:27] + "..."

# Get git branch (truncate if > 20 chars)
branch = ""
full_branch = ""
try:
    result = subprocess.run(
        ["git", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD"],
        capture_output=True,
        text=True,
        timeout=1,
    )
    if result.returncode == 0:
        full_branch = result.stdout.strip()
        branch = full_branch if full_branch != "HEAD" else ""
        if len(branch) > 20:
            branch = branch[:17] + "..."
except Exception:
    pass

TICKET_DIR = os.path.expanduser("~/.claude/session-ticket")


def ticket_settings():
    """Machine-local ticket prefix and URL template (e.g. ORIG, https://.../{}); empty when unset."""
    try:
        with open(os.path.expanduser("~/.claude/statusline.local.json")) as f:
            settings = json.load(f)
        return settings["ticket_prefix"], settings["ticket_url"]
    except (OSError, ValueError, KeyError):
        return "", ""


def current_ticket(branch_name, session_id, prefix):
    """Ticket from the branch name, else from the file the prompt hook wrote for this session."""
    match = re.search(rf"{re.escape(prefix)}-(\d+)", branch_name, re.IGNORECASE)
    if match:
        return f"{prefix.upper()}-{match.group(1)}"
    try:
        with open(os.path.join(TICKET_DIR, session_id)) as f:
            return f.read().strip()
    except OSError:
        return ""


ticket_prefix, ticket_url = ticket_settings()
ticket = current_ticket(full_branch, data.get("session_id", "none"), ticket_prefix) if ticket_prefix else ""

# Calculate current context window usage (accurate percentage)
ctx = data.get("context_window", {})
pct = ctx.get("used_percentage") or 0

# Color: red at 90%+, otherwise cyan
tok_color = red if pct >= 90 else c
tok_display = f"{pct:.0f}%"

# Build output
# Format:  dir ·  branch ·  4k
parts = []

# Directory with symbol
parts.append(f"{w}{icon_dir} {dir_name}{r}")

# Branch with symbol (if in git repo)
if branch:
    parts.append(f"{d}·{r}")
    parts.append(f"{g}{icon_branch} {branch}{r}")

# Linear ticket for the work, as a clickable OSC 8 link
if ticket:
    link = f"\033]8;;{ticket_url.format(ticket)}\033\\{ticket}\033]8;;\033\\"
    parts.append(f"{d}·{r}")
    parts.append(f"{c}{link}{r}")

# Context usage with icon (red at 90%+)
parts.append(f"{d}·{r}")
parts.append(f"{tok_color}{icon_tokens} {tok_display}{r}")

# Model and reasoning effort level, colored per model family
model = data.get("model", {})
model_name = model.get("display_name", "")
routed = routed_model_id(data.get("transcript_path", "")) if routed_model_id else ""
if routed and routed != model.get("id", ""):
    model = {"id": routed}
    model_name = routed.removeprefix("claude-")
effort = data.get("effort", {}).get("level", "")
if model_name:
    haystack = f"{model.get('id', '')} {model_name}".lower()
    model_color = next(
        (color for key, color in MODEL_COLORS if key in haystack), ansi_red
    )
    model_display = f"{model_name} {effort}".rstrip()
    parts.append(f"{d}·{r}")
    parts.append(f"{model_color}{icon_model} {model_display}{r}")

# The gateway wrapper appends its quota segment to our last non-blank line. A
# reset-only second line counts as non-blank, which pushes that segment off line one.
print(" ".join(parts))
print(r)
