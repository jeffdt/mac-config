#!/bin/bash
# wt-prune-daily.sh: unattended worktree cleanup across every main checkout in
# ~/r, run weekday mornings by the com.jeff.wt-prune-daily LaunchAgent.
#
# A branch is only ever deleted when it is merged; every other removal keeps
# the local branch, and removal is never forced, so wt refuses to touch a
# worktree with uncommitted changes. Removing a clean worktree loses nothing.
#
# A branch with no commits since it was created counts as "integrated" to wt,
# and plans/ and specs/ are gitignored, so neither makes a worktree look in use.
# Both are kept: a worktree with files there, or a never-committed branch, is
# only removed as an orphan once its branch has been untouched for ORPHAN_DAYS.
#
#   clean + merged (wt integrated, or GitHub PR merged)  -> remove, delete branch
#   clean + GitHub PR closed                             -> remove, keep branch
#   clean + no upstream + branch untouched > ORPHAN_DAYS -> remove, keep branch
#   anything else older than AGING_DAYS                  -> flag as aging
#
# Aging worktrees are written to $REPORT and announced with a Hammerspoon
# banner; clicking it opens a Claude session running /wt:prune to triage them.
set -uo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

ORPHAN_DAYS=7
AGING_DAYS=14
REPOS_ROOT="$HOME/r"
STATE_DIR="$HOME/.local/share/wt-prune"
LOG_FILE="$STATE_DIR/history.log"
REPORT="$STATE_DIR/aging.md"

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

mkdir -p "$STATE_DIR"
now_ts() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
log() { [[ "$DRY_RUN" == 1 ]] && echo "DRY $*" || echo "$(now_ts) AUTO $*" >> "$LOG_FILE"; }

# Prints "merged", "closed", "open" or "none" for a branch's most recent PR.
pr_state() {
  local slug="$1" branch="$2" state
  state=$(gh pr list --repo "$slug" --head "$branch" --state all --limit 1 \
            --json state --jq '.[0].state // ""' 2>/dev/null) || { echo "unknown"; return; }
  case "$state" in
    MERGED) echo merged ;;
    CLOSED) echo closed ;;
    OPEN)   echo open ;;
    *)      echo none ;;
  esac
}

remove_worktree() {
  local repo="$1" branch="$2" branch_flag="$3" reason="$4"
  if [[ "$DRY_RUN" == 1 ]]; then
    echo "DRY would remove $(basename "$repo")/$branch ($reason, $branch_flag)"
    removed+=("$(basename "$repo")/$branch ($reason)")
    return
  fi
  if wt remove -y --foreground "$branch_flag" -C "$repo" "$branch" >/dev/null 2>&1; then
    log "$(basename "$repo") $branch removed ($reason)"
    removed+=("$(basename "$repo")/$branch ($reason)")
  else
    log "$(basename "$repo") $branch remove-failed ($reason)"
    aging+=("$(basename "$repo")|$branch|?|remove failed ($reason)")
  fi
}

removed=()
aging=()   # "repo|branch-or-path|age|reason"

for repo in "$REPOS_ROOT"/*/; do
  repo="${repo%/}"
  # Main checkouts have a .git directory; wt's sibling worktrees have a .git file.
  [[ -d "$repo/.git" ]] || continue
  slug=$(git -C "$repo" remote get-url origin 2>/dev/null \
           | sed -E 's#^(git@github\.com:|https://github\.com/)##; s#\.git$##')

  rows=$(wt list --format json -C "$repo" 2>/dev/null | jq -r --argjson now "$(date +%s)" '
    .items[]
    | select(.worktree.main | not)
    | select((.worktree.path | endswith(".pr-review")) | not)
    | [ (.branch // ""),
        .worktree.path,
        ((($now - (.head.committed_at | fromdateiso8601)) / 86400) | floor),
        (if ([.worktree.changes | to_entries[] | select(.value == true)] | length) > 0 then "dirty" else "clean" end),
        (if .upstream then "upstream" else "local" end),
        (.display.state // "") ]
    | join("|")') || continue

  while IFS='|' read -r branch path age tree upstream state; do
    [[ -z "$path" ]] && continue
    name="${branch:-(detached) $(basename "$path")}"

    if [[ -z "$branch" ]]; then
      (( age > AGING_DAYS )) && aging+=("$(basename "$repo")|$name|$age|detached HEAD")
      continue
    fi

    if [[ "$tree" == "dirty" ]]; then
      (( age > AGING_DAYS )) && aging+=("$(basename "$repo")|$name|$age|uncommitted changes")
      continue
    fi

    if [[ -n "$(ls -A "$path/plans" "$path/specs" 2>/dev/null)" ]]; then
      (( age > AGING_DAYS )) && aging+=("$(basename "$repo")|$name|$age|files in plans/ or specs/")
      continue
    fi

    # Last reflog entry covers branch creation, commits and resets, unlike commit age.
    touched=$(git -C "$repo" log -g -1 --format=%ct "refs/heads/$branch" 2>/dev/null || echo 0)
    touched_age=$(( ($(date +%s) - ${touched:-0}) / 86400 ))
    (( touched_age < age )) && age=$touched_age
    never_committed=0
    (( $(git -C "$repo" reflog show "refs/heads/$branch" 2>/dev/null | wc -l) <= 1 )) && never_committed=1

    if [[ "$state" == "integrated" && "$never_committed" == 0 ]]; then
      remove_worktree "$repo" "$branch" -D "merged"
      continue
    fi

    pr="none"
    [[ -n "$slug" ]] && pr=$(pr_state "$slug" "$branch")
    case "$pr" in
      merged) remove_worktree "$repo" "$branch" -D "PR merged" ;;
      closed) remove_worktree "$repo" "$branch" --no-delete-branch "PR closed" ;;
      *)
        if [[ "$upstream" == "local" ]] && (( age > ORPHAN_DAYS )); then
          remove_worktree "$repo" "$branch" --no-delete-branch "orphan ${age}d"
        elif (( age > AGING_DAYS )); then
          case "$pr" in
            open)    why="PR still open" ;;
            unknown) why="PR lookup failed" ;;
            *)       why="pushed, no PR" ;;
          esac
          aging+=("$(basename "$repo")|$name|$age|$why")
        fi
        ;;
    esac
  done <<< "$rows"
done

{
  echo "# Aging worktrees ($(date +%Y-%m-%d))"
  echo
  if [[ ${#aging[@]} -eq 0 ]]; then
    echo "None. Nothing older than ${AGING_DAYS}d is stuck."
  else
    echo "Older than ${AGING_DAYS}d and not safe to auto-remove. Triage with /wt:prune from ~/r."
    echo
    for entry in "${aging[@]}"; do
      IFS='|' read -r r b a why <<< "$entry"
      echo "- \`$r/$b\` (${a}d): $why"
    done
  fi
  if [[ ${#removed[@]} -gt 0 ]]; then
    echo
    echo "## Removed this run"
    echo
    for entry in "${removed[@]}"; do echo "- \`$entry\`"; done
  fi
} > "$( [[ "$DRY_RUN" == 1 ]] && echo /dev/stdout || echo "$REPORT" )"

[[ ${#removed[@]} -eq 0 && ${#aging[@]} -eq 0 ]] && exit 0

message="${#removed[@]} removed, ${#aging[@]} aging"
[[ ${#aging[@]} -gt 0 ]] && message+=". Click to triage."
if [[ "$DRY_RUN" == 1 ]]; then
  echo "DRY banner: $message"
  exit 0
fi

# Kept in a global so Hammerspoon doesn't garbage-collect the click callback.
banner_lua='_G.wtPruneBanner = hs.notify.new(function()
  require("tentacle").launch("/wt:prune", "~/r", { surface = "wt", action = "prune" })
end, { title = "wt-prune", informativeText = _cli.args[#_cli.args], withdrawAfter = 0 }):send()'

if ! { pgrep -xq Hammerspoon && hs -q -t 10 -c "$banner_lua" -- "$message" >/dev/null 2>&1; }; then
  osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title "wt-prune"' -e 'end run' "$message"
fi
