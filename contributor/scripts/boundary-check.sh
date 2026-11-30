#!/usr/bin/env bash
# Checks that the changes of a worktree stay inside the boundary contract.
#
# Usage: boundary-check.sh --plan <plan file> [--step <id>] [--dir <worktree>]
#
#   --step  also check against the Owns field of this step.
#   --dir   the worktree to check. Default: the work folder of the plan (field "Worktree").
#
# The changes are the commits since the base branch, plus the uncommitted changes and the new files.
# Exit codes:
#   0  all changes are inside the boundaries
#   1  a changed file is outside "Owns" of the contract (or of the step)
#   2  a change touches a frozen interface
#   3  both
# For exit codes 1 to 3, stop and do workflow/boundary-crossing.md.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

parse_plan_arg "$@"
load_plan
step=""
dir="$FEATURE_DIR"
set -- "${ARGS[@]+"${ARGS[@]}"}"
while [ $# -gt 0 ]; do
  case "$1" in
    --step) step="$2"; shift 2 ;;
    --dir) dir="$2"; shift 2 ;;
    *) die "Unknown argument: $1" ;;
  esac
done
[ -d "$dir" ] || die "The worktree $dir does not exist."
[ -f "$CONTRACT" ] || die "The contract $CONTRACT does not exist."
[ -n "$step" ] && [ -z "$(step_line "$step")" ] && die "Step $step is not in the plan."

cd "$dir"
# A step is compared with the feature branch: the steps that are merged already are not part of it.
# The full feature is compared with the base commit of the plan. Without a base commit, the script
# uses the last common commit with the base branch.
if [ -n "$step" ]; then
  base="$(git merge-base HEAD "$FEATURE_BRANCH")" || die "No common commit with the feature branch $FEATURE_BRANCH."
elif [ -n "$BASE_COMMIT" ]; then
  git merge-base --is-ancestor "$BASE_COMMIT" HEAD 2>/dev/null \
    || die "The base commit $BASE_COMMIT is not in the history of HEAD. Correct the field \"Base commit\" of the plan."
  base="$BASE_COMMIT"
else
  base="$(git merge-base HEAD "$BASE_BRANCH")" || die "No common commit with the base branch $BASE_BRANCH."
fi

LOCATION="$(plan_field Location)"
if [ "$LOCATION" = "checkout" ]; then
  # In the checkout, the user and the IDE change other files. Check only what goes into the commits.
  changed="$( { git diff --name-only "$base" HEAD; git diff --name-only --cached; } | sort -u)"
  other="$( { git diff --name-only; git ls-files --others --exclude-standard; } | sort -u)"
  if [ -n "$other" ]; then
    echo "Not checked (not staged, in the checkout): $(echo "$other" | wc -l) files."
  fi
else
  # Changed files: committed since base, uncommitted, and untracked (not ignored).
  changed="$( { git diff --name-only "$base" HEAD; git diff --name-only HEAD; git ls-files --others --exclude-standard; } | sort -u)"
fi
if [ -z "$changed" ]; then
  echo "No changes."
  exit 0
fi

owns="$(contract_owns)"
[ -n "$owns" ] || die "The contract has no paths in the section \"Owns\"."
step_paths=""
[ -n "$step" ] && step_paths="$(step_owns "$step")"

result=0
outside=()
while read -r f; do
  if ! file_in_paths "$f" <<< "$owns"; then
    outside+=("$f (not in the contract)")
  elif [ -n "$step" ] && ! file_in_paths "$f" <<< "$step_paths"; then
    outside+=("$f (not in step $step)")
  fi
done <<< "$changed"
if [ ${#outside[@]} -gt 0 ]; then
  result=1
  echo "OUTSIDE OWNS:"
  printf '  %s\n' "${outside[@]}"
fi

# Frozen interfaces: a changed line (added or removed) of the file contains the symbol as a word.
# A moved file: "git diff -M --name-status" gives "R<score> <old path> <new path>". Then the script
# compares the old path with the new path, so that only the changed lines count.
renames="$(git diff -M --name-status "$base" 2>/dev/null | awk -F'\t' '$1 ~ /^R/ { print $2 "\t" $3 }')"
frozen_hits=()
while IFS=$'\t' read -r path symbol; do
  [ -z "$path" ] && continue
  grep -qxF "$path" <<< "$changed" || continue
  old_path="$(awk -F'\t' -v p="$path" '$2 == p { print $1; exit }' <<< "$renames")"
  if [ -n "$old_path" ]; then
    file_diff="$(git diff -M -U0 "$base" -- "$old_path" "$path" 2>/dev/null || true)"
  else
    file_diff="$( { git diff -U0 "$base" -- "$path"; git diff -U0 HEAD -- "$path"; } 2>/dev/null || true)"
  fi
  if grep -E '^[-+]' <<< "$file_diff" | grep -vE '^(\+\+\+|---) ' | grep -qwF -- "$symbol"; then
    frozen_hits+=("$path: $symbol")
  fi
done < <(contract_frozen)
if [ ${#frozen_hits[@]} -gt 0 ]; then
  result=$((result + 2))
  echo "FROZEN INTERFACE CHANGED:"
  printf '  %s\n' "${frozen_hits[@]}"
fi

if [ "$result" -eq 0 ]; then
  echo "OK: $(wc -l <<< "$changed") changed files, all inside the boundaries."
else
  echo "Stop. Do workflow/boundary-crossing.md before you continue."
fi
exit "$result"
