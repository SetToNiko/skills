#!/usr/bin/env bash
# Merges the finished steps of a wave into the feature branch, with a linear history.
#
# Usage: wave-merge.sh --plan <plan file> S2 S3 S4
#
# For each step, in the order that you give:
#   1. Checks that the step worktree has no uncommitted changes, and that the step branch has
#      exactly one commit after the feature branch. (The implementer makes this commit, in the
#      commit format of the project.)
#   2. Runs the boundary check for the step (boundary-check.sh --step).
#   3. Rebases the step branch on the feature branch, then moves the feature branch to it (fast-forward).
#   4. Marks the step as done in the plan.
# Then the script runs the tests one time in the feature worktree.
# If the tests fail, it undoes all merges of this run, and it merges and tests each step alone.
# A step that fails a check is skipped. It stays in its worktree. The output gives the reason.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

parse_plan_arg "$@"
load_plan
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "Give one or more step IDs. Example: wave-merge.sh --plan <file> S2 S3"
SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ -d "$FEATURE_DIR" ] || die "The feature worktree $FEATURE_DIR does not exist."
cd "$FEATURE_DIR"
[ "$(git branch --show-current)" = "$FEATURE_BRANCH" ] || die "The feature worktree is not on $FEATURE_BRANCH."
[ -z "$(git status --porcelain)" ] || die "The feature worktree has uncommitted changes."
mkdir -p "$LOG_DIR"

merged=()
skipped=()
skip() { skipped+=("$1: $2"); echo "  SKIPPED $1: $2"; }

run_tests() {
  [ -z "$TEST_CMD" ] && return 0
  (cd "$FEATURE_DIR" && bash -c "$TEST_CMD") > "$1" 2>&1
}

# Checks, rebases, and fast-forwards one step. Returns 1 if a check fails.
merge_one() {
  local step="$1" path branch ahead log
  path="$(step_worktree "$step")"
  branch="$(step_branch "$step")"
  log="$LOG_DIR/$step.log"
  echo "Step $step"
  [ -d "$path" ] || { skip "$step" "no worktree at $path"; return 1; }
  [ -z "$(git -C "$path" status --porcelain)" ] || { skip "$step" "the worktree has uncommitted changes"; return 1; }
  ahead="$(git rev-list --count "$FEATURE_BRANCH..$branch")"
  [ "$ahead" -eq 1 ] || { skip "$step" "the step must have exactly 1 commit. It has $ahead."; return 1; }
  if ! "$SCRIPTS/boundary-check.sh" --plan "$PLAN" --step "$step" --dir "$path" > "$log" 2>&1; then
    skip "$step" "the boundary check failed. Log: $log"
    return 1
  fi
  if ! git -C "$path" rebase --quiet "$FEATURE_BRANCH" >> "$log" 2>&1; then
    git -C "$path" rebase --abort || true
    skip "$step" "the rebase on $FEATURE_BRANCH has a conflict. Log: $log"
    return 1
  fi
  git merge --quiet --ff-only "$branch" >> "$log" 2>&1 || { skip "$step" "the fast-forward failed. Log: $log"; return 1; }
  mark_step "$step" "done"
  merged+=("$step")
  echo "  MERGED"
}

start="$(git rev-parse HEAD)"
for step in "$@"; do merge_one "$step" || true; done

if [ ${#merged[@]} -gt 0 ] && ! run_tests "$LOG_DIR/wave.log"; then
  echo "The tests of the wave fail (log: $LOG_DIR/wave.log). Undo the merges, and test each step alone."
  git reset --quiet --hard "$start"
  for step in "${merged[@]}"; do mark_step "$step" open; done
  merged=()
  for step in "$@"; do
    case " ${skipped[*]:-} " in *" $step: "*) continue ;; esac
    before="$(git rev-parse HEAD)"
    merge_one "$step" || continue
    if ! run_tests "$LOG_DIR/$step.test.log"; then
      git reset --quiet --hard "$before"
      mark_step "$step" open
      unset 'merged[${#merged[@]}-1]'
      skip "$step" "the tests fail after the merge. Log: $LOG_DIR/$step.test.log"
    fi
  done
fi

for step in "${merged[@]+"${merged[@]}"}"; do plan_log "step $step merged"; done

echo
echo "Merged: ${merged[*]:-none}"
if [ ${#skipped[@]} -gt 0 ]; then
  echo "Skipped:"
  printf '  %s\n' "${skipped[@]}"
  exit 1
fi
