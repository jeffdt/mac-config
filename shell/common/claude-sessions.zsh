# ccfind: find past Claude Code sessions whose transcript mentions every given keyword.
# Prints most hits on the first keyword first: date, hit count, session id, cwd, branch, first prompt, PR links,
# and a ready-to-run resume command. Subagent transcripts are skipped.
# Usage: ccfind <keyword> [keyword...]   (case-insensitive, all must match)
ccfind() {
  if (( $# == 0 )); then
    print -u2 "usage: ccfind <keyword> [keyword...]"
    return 2
  fi
  if ! command -v jq >/dev/null; then
    print -u2 "ccfind: jq is required"
    return 1
  fi

  setopt localoptions nullglob
  local root="$HOME/.claude/projects"
  local -a files=("$root"/*/*.jsonl)
  local kw
  for kw in "$@"; do
    (( ${#files} )) || break
    files=("${(@f)$(grep -lis -- "$kw" "${files[@]}")}")
    files=(${files:#})
  done
  if (( ! ${#files} )); then
    print -u2 "ccfind: no sessions match: $*"
    return 1
  fi

  # Encoded project dirs and session ids never contain spaces, so "hits path" splits safely.
  local row f id cwd branch prompt prs hits
  for row in ${(f)"$(for f in "${files[@]}"; do print "$(grep -ci -- "$1" "$f") $f"; done | sort -nr)"}; do
    hits=${row%% *}
    f=${row#* }
    id=${f:t:r}
    cwd=$(jq -rn 'first(inputs | .cwd // empty)' "$f" 2>/dev/null)
    branch=$(jq -rn 'first(inputs | .gitBranch // empty | select(. != "HEAD"))' "$f" 2>/dev/null)
    prompt=$(jq -rn 'first(inputs | select(.type == "user") | .message.content
      | if type == "string" then . else (map(select(.type == "text") | .text) | join(" ")) end
      | select(length > 0 and (startswith("<") | not)))' "$f" 2>/dev/null)
    # Most-mentioned first, as those are usually the session's own PRs. The character class
    # rejects placeholders like <org>/<repo>; the grep -v drops the bare org/repo form.
    prs=$(grep -oE 'https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+' "$f" \
      | grep -v '/org/repo/' | sort | uniq -c | sort -nr | head -5 | awk '{printf "%s ", $2}')

    print -P "%B$(stat -f '%Sm' -t '%Y-%m-%d %H:%M' "$f")%b  ${hits} hits  ${id}"
    print "  cwd:    ${cwd:-?}${cwd:+$([[ -d $cwd ]] || print ' (gone)')}"
    [[ -n $branch ]] && print "  branch: $branch"
    print "  prompt: ${${prompt//$'\n'/ }[1,160]}"
    [[ -n $prs ]] && print "  PRs:    $prs"
    print "  resume: cd ${(q)cwd} && claude --resume $id"
    print
  done
}
