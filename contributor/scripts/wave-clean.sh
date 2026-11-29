#!/usr/bin/env bash
# Removes the worktrees and branches of steps.
#
# Usage: wave-clean.sh --plan <plan file> [--force] S2 S3
#
# Without --force, the script removes only the steps that are in the feature branch.
# With --force, it also removes the steps that are not in the feature branch. Their changes are lost.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

parse_plan_arg "$@"
load_plan
set -- "${ARGS[@]+"${ARGS[@]}"}"
force="no"
if [ "${1:-}" = "--force" ]; then force="yes"; shift; fi
[ $# -ge 1 ] || die "Give one or more step IDs. Example: wave-clean.sh --plan <file> S2 S3"
cd "$FEATURE_DIR"

for step in "$@"; do
  path="$(step_worktree "$step")"
  branch="$(step_branch "$step")"
  if ! git show-ref --quiet "refs/heads/$branch"; then
    [ -d "$path" ] && git worktree remove --force "$path"
    echo "$step: removed (no branch)"
    continue
  fi
  dirty="no"
  [ -d "$path" ] && [ -n "$(git -C "$path" status --porcelain)" ] && dirty="yes"
  if [ "$dirty" = "no" ] && git merge-base --is-ancestor "$branch" "$FEATURE_BRANCH"; then
    [ -d "$path" ] && git worktree remove "$path"
    git branch --quiet -D "$branch"
    echo "$step: removed (in the feature branch)"
  elif [ "$force" = "yes" ]; then
    [ -d "$path" ] && git worktree remove --force "$path"
    git branch --quiet -D "$branch"
    echo "$step: removed (not merged, --force)"
  else
    echo "$step: kept, because it is not in the feature branch. Use --force to remove it."
  fi
done
rmdir "$LOG_DIR" "$STEP_ROOT" 2>/dev/null || true
