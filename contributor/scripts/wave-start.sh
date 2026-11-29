#!/usr/bin/env bash
# Starts a wave of a plan in parallel mode. Makes one worktree and one branch for each step,
# from the current commit of the feature branch.
#
# Usage: wave-start.sh --plan <plan file> S2 S3 S4
#
# The script stops before it changes anything if one of these checks fails:
#   - The feature worktree exists, is on the feature branch, and has no uncommitted changes.
#   - The number of steps is not more than "Max subagents" of the plan.
#   - Each step is in the plan, is not done, and has an Owns field.
#   - Each path that a step owns is inside "Owns" of the contract.
#   - Each step that a step depends on is done.
#   - No two steps own the same file.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

parse_plan_arg "$@"
load_plan
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "Give one or more step IDs. Example: wave-start.sh --plan <file> S2 S3"
if [ "$MAX_SUBAGENTS" -gt 0 ] && [ $# -gt "$MAX_SUBAGENTS" ]; then
  die "The plan allows $MAX_SUBAGENTS subagents at the same time. You gave $# steps."
fi

[ -d "$FEATURE_DIR" ] || die "The feature worktree $FEATURE_DIR does not exist."
cd "$FEATURE_DIR"
[ "$(git branch --show-current)" = "$FEATURE_BRANCH" ] || die "The feature worktree is not on $FEATURE_BRANCH."
[ -z "$(git status --porcelain)" ] || die "The feature worktree has uncommitted changes. Commit them first."

owns="$(contract_owns)"
for step in "$@"; do
  [ -n "$(step_line "$step")" ] || die "Step $step is not in the plan."
  step_is_done "$step" && die "Step $step is already done."
  [ -n "$(step_owns "$step")" ] || die "Step $step has no Owns field."
  while read -r path; do
    file_in_paths "$path" <<< "$owns" || die "Step $step owns '$path', but the contract does not own it."
  done < <(step_owns "$step")
  while read -r dependency; do
    step_is_done "$dependency" || die "Step $step depends on $dependency. Merge $dependency first."
  done < <(step_depends "$step")
  [ -e "$(step_worktree "$step")" ] && die "The worktree of $step exists. Run wave-clean.sh first."
  git show-ref --quiet "refs/heads/$(step_branch "$step")" && die "The branch of $step exists. Run wave-clean.sh first."
done

steps=("$@")
for ((i = 0; i < ${#steps[@]}; i++)); do
  for ((j = i + 1; j < ${#steps[@]}; j++)); do
    while read -r a; do
      while read -r b; do
        paths_overlap "$a" "$b" && die "Steps ${steps[i]} and ${steps[j]} both own '$a' / '$b'. Put them in different waves."
      done < <(step_owns "${steps[j]}")
    done < <(step_owns "${steps[i]}")
  done
done

mkdir -p "$STEP_ROOT" "$LOG_DIR"
for step in "$@"; do
  git worktree add --quiet -b "$(step_branch "$step")" "$(step_worktree "$step")" HEAD
done

echo "Wave started. Give each implementer its step ID and its worktree:"
for step in "$@"; do
  echo "  $step  $(step_worktree "$step")"
done
