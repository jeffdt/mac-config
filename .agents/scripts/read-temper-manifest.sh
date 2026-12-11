#!/bin/bash
# Prints the temper manifest for the open PR, or for the branch when no PR exists yet.
dir=.claude/local/temper-manifests
PR_NUM=$(gh pr view --json number -q .number 2>/dev/null)
BRANCH_KEY=$(git branch --show-current 2>/dev/null | tr '/' '-')
cat "$dir/pr-${PR_NUM}.md" 2>/dev/null \
  || cat "$dir/branch-${BRANCH_KEY}.md" 2>/dev/null \
  || echo "No manifest — first temper run"
