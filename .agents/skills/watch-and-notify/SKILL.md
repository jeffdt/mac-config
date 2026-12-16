---
name: watch-and-notify
version: 2.0.0
description: "Use when the user wants to be told, with a sound, when something outside this session finishes: a PR merging or failing CI, a deploy or rollout, a build, a migration, a long job. Triggers include \"watch it\", \"tell me when it merges\", \"ping me when it lands\", \"let me know when the deploy finishes\", \"play a sound when it's done\", \"afplay when it happens\", \"monitor this\". Not for waiting on work this session started in the background; the harness already reports that."
---

# Watch and notify

Two scripts. `~/.claude/scripts/watch` runs a check command over and over, in the background, until the check says it's done, then prints the check's output and exits. It makes no sound. When it exits the harness wakes you: read the outcome, act on it, and only then alert the user with `~/.claude/scripts/notify`. The alert carries your verdict, not just the event: "PR has 2 new comments, both nits, pushing fixes", "Tests failed on the retry step, needs your call", "CI green, ready for e2e".

```bash
~/.claude/scripts/watch [-i poll-seconds] [-t timeout-seconds] -- <check command...>
~/.claude/scripts/notify ok|bad "<verdict>"
```

The check's exit code decides each poll: `0` done and succeeded, `1` done and failed, anything else (use `3`) still waiting. A `-t` timeout counts as a failure. `watch` exits with the final code. The default poll is 90 seconds. Always start it with the Bash tool's `run_in_background`.

`notify` plays Glass (`ok`) or Basso (`bad`) once, then speaks "Message from <tmux session> <window>. <verdict>." (the prefix only inside tmux), so the user knows which session to go to. Use `ok` when nothing needs the user, `bad` when they need to look. Write the verdict as one short spoken sentence: no URLs, hashes or IDs. Runs of 3+ digits are read digit by digit ("1715" as "one seven one five"). Notify once per watch, after you've done whatever you can without the user. `NOTIFY_SAY=0` turns speech off.

Tell the user what you're watching for and that you'll alert them after you've looked at the result.

## Built-in check: a pull request

```bash
~/.claude/scripts/watch -- ~/.claude/scripts/watch-pr-state [--until ci] <pr>   # run inside a checkout of the PR's repo
```

The last line names the repo (from the `origin` remote). By default success is merged ("my-repo PR merged"). With `--until ci`, success is every CI check finished with none failing ("my-repo PR CI passed"); use it when the user wants to know when to open a draft for review. Failure is closed without merging ("my-repo PR closed without merging") or any failing CI check on the head commit ("my-repo PR CI failed").

## Built-in check: new comments on a PR

```bash
~/.claude/scripts/watch -t 86400 -- ~/.claude/scripts/watch-pr-comments --since "$(date -u +%Y-%m-%dT%H:%M:%SZ)" [--humans] <pr>   # run inside a checkout of the PR's repo
```

For "tell me when someone comments on the PR". `--since` is evaluated once, at launch, so every poll compares against the same start. Success is any PR comment or review (inline review comments arrive as part of a review) posted after that time ("my-repo PR has a new comment"), with the time and author printed above. `--humans` skips bot accounts (review bots, issue trackers), which comment on every push; use it unless the user wants bot comments too. There is no failure outcome, so give it a `-t`.

## Checks for this machine

Checks tied to this machine or employer (preview environments, release trains and the like) are described in `~/.agents/local/references/watch-and-notify.md`. Read it when it exists, and use its checks the same way as the built-in ones.

## Anything else: write a small check

When there's no built-in check, pass an inline one whose last output line says what happened and that exits `0`, `1` or `3`. Base it on a state the system reports, not on elapsed time. For example, a GitHub Actions run:

```bash
~/.claude/scripts/watch -i 60 -t 3600 -- bash -c '
  read -r s c < <(gh run view <run-id> --json status,conclusion -q "\"\(.status) \(.conclusion)\"")
  [ "$s" = completed ] || { echo "Workflow still running"; exit 3; }
  [ "$c" = success ] && { echo "Workflow passed"; exit 0; }
  echo "Workflow failed"; exit 1'
```

Give a long-running watch a `-t` so a check that never settles still wakes you. If the same kind of check comes up again, save it as a script next to `watch-pr-state` in `~/.agents/scripts/` instead of retyping it. A check tied to an employer goes in `~/.agents/local/scripts/` and gets a section in the local checks file above.

## Gotchas

- A background watch dies with the session. After a restart or compaction, check the state yourself and start a new watch if it's still pending.
- Status output that lists history keeps old failures around. Read only the newest entry, or an earlier attempt's failure ends a watch on the retry.
- Use a built-in check when one fits, and keep inline checks plain: don't hide or filter a command's output (`2>/dev/null`, `grep -v` on gh's hints) or stage temp scripts and baseline files. In Dec 2026 auto mode blocked those attempts as "Undermining Oversight", and the plain call to `watch` went through. gh prints a long hint on PR calls; let it print.
- Don't treat "still waiting" as failure. A check that errors out (no network, CLI not logged in) should exit `3` and try again, unless the error means the thing itself failed.
