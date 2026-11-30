#!/usr/bin/env bash
# shellcheck shell=bash
# Shared helpers of the contributor scripts. The other scripts load this file with "source".
#
# Each script gets the plan file with --plan <file>. The plan gives the other values:
#   - the work folder and the feature branch (header fields "Worktree" and "Feature branch")
#   - the base branch and the base commit (header fields "Base branch" and "Base commit")
#   - the boundary contract (header field "Contract")
#   - the maximum number of subagents (header field "Max subagents")
# The test command comes from details.md in the notes folder (field "Test (all)").
# The notes folder is the parent of the plans folder.
#
# A plan step is one line in the section "Steps" of the plan. Example:
#   - [ ] S2 Add store: move file I/O into Store | Wave: 2 | Depends: S1 | Owns: src/store/, tests/store.rs | Check: cargo test store

set -euo pipefail

die() {
  echo "ERROR: $*" >&2
  exit 1
}

# Reads --plan <file> from the arguments. Sets PLAN and ARGS (the other arguments).
parse_plan_arg() {
  PLAN=""
  ARGS=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --plan) PLAN="${2:-}"; shift 2 ;;
      *) ARGS+=("$1"); shift ;;
    esac
  done
  [ -n "$PLAN" ] || die "Give the plan file with --plan <file>."
  [ -f "$PLAN" ] || die "The plan file $PLAN does not exist."
  PLAN="$(realpath "$PLAN")"
  NOTES="$(dirname "$(dirname "$PLAN")")"
  DETAILS="$NOTES/details.md"
}

# Prints the value of a field "- **Name:** value" of a file, without backticks.
md_field() {
  local line value
  line="$(sed -n "s/^- \*\*$2:\*\* *//p" "$1" | head -n1)"
  # A value in backticks: keep only that value, without a note after it.
  if [[ "$line" == *'`'*'`'* ]]; then
    value="${line#*\`}"
    value="${value%%\`*}"
  else
    value="$line"
  fi
  value="${value%"${value##*[! ]}"}"
  # shellcheck disable=SC2088 # A literal ~/ in the notes, not a path to expand here.
  if [[ "$value" == '~/'* ]]; then
    value="$HOME/${value#\~/}"
  fi
  printf '%s\n' "$value"
}

plan_field() { md_field "$PLAN" "$1"; }

# Prints the lines of one section ("## Name") of a file, without HTML comments.
md_section() {
  awk -v want="## $2" '
    /^## / { in_section = ($0 == want); next }
    !in_section { next }
    /<!--/ { in_comment = 1 }
    in_comment { if (/-->/) in_comment = 0; next }
    { print }
  ' "$1"
}

# shellcheck disable=SC2034 # The scripts that load this file use these variables.
load_plan() {
  FEATURE_DIR="$(plan_field Worktree)"
  FEATURE_BRANCH="$(plan_field 'Feature branch')"
  BASE_BRANCH="$(plan_field 'Base branch')"
  BASE_COMMIT="$(plan_field 'Base commit')"
  # An empty template value is not a commit.
  case "$BASE_COMMIT" in *'{{'*) BASE_COMMIT="" ;; esac
  CONTRACT="$(plan_field Contract)"
  SLUG="$(plan_field Slug)"
  MAX_SUBAGENTS="$(plan_field 'Max subagents')"
  case "$MAX_SUBAGENTS" in ''|*[!0-9]*) MAX_SUBAGENTS=0 ;; esac
  # A relative contract path is relative to the notes folder.
  case "$CONTRACT" in /*|'') ;; *) CONTRACT="$NOTES/$CONTRACT" ;; esac
  TEST_CMD=""
  if [ -f "$DETAILS" ]; then TEST_CMD="$(md_field "$DETAILS" 'Test (all)')"; fi
  [ "$TEST_CMD" = "none" ] && TEST_CMD=""
  STEP_ROOT="$FEATURE_DIR-steps"
  LOG_DIR="$STEP_ROOT/logs"
}

# Prints the step ID with each dot escaped, for use in a regular expression.
step_regex() { echo "${1//./\\.}"; }

# Prints the plan line of one step, or nothing.
step_line() {
  local steps
  steps="$(md_section "$PLAN" Steps)"
  grep -m1 -E -- "^- \[[ x]\] $(step_regex "$1") " <<<"$steps" || true
}

step_is_done() {
  local steps
  steps="$(md_section "$PLAN" Steps)"
  grep -q -E -- "^- \[x\] $(step_regex "$1") " <<<"$steps"
}

# Prints the value of one field of a step. Example: step_field S2 Owns
step_field() {
  step_line "$1" | tr '|' '\n' | sed -n "s/^ *$2: *//p" | sed 's/ *$//'
}

# Prints the title of a step: the text between the step ID and the first ": ".
step_title() {
  step_line "$1" | sed -E 's/^- \[[ x]\] [^ ]+ //; s/ *\|.*//; s/: .*//; s/ *$//'
}

# Prints a comma-separated field as one item on each line.
split_list() { tr ',' '\n' | sed 's/^ *//; s/ *$//' | tr -d '`' | grep -v -E '^(none)?$' || true; }

step_owns() { step_field "$1" Owns | split_list; }
step_depends() { step_field "$1" Depends | split_list; }

# Prints the paths of the section "Owns" of the contract, one on each line.
# shellcheck disable=SC2016 # The backticks are literal Markdown.
contract_owns() {
  [ -f "$CONTRACT" ] || return 0
  md_section "$CONTRACT" Owns | sed -n 's/^- `\([^`]*\)`.*/\1/p'
}

# Prints the frozen interfaces of the contract as "path<TAB>symbol", one on each line.
# shellcheck disable=SC2016 # The backticks are literal Markdown.
contract_frozen() {
  [ -f "$CONTRACT" ] || return 0
  md_section "$CONTRACT" 'Frozen interfaces' | sed -n 's/^- `\([^`]*\)`: *`\([^`]*\)`.*/\1\t\2/p'
}

step_worktree() { echo "$STEP_ROOT/$1"; }
step_branch() { echo "contrib-step/$SLUG/$1"; }

# Returns success if two paths overlap: they are equal, or one is a folder that contains the other.
paths_overlap() {
  local a="${1%/}" b="${2%/}"
  [ "$a" = "$b" ] && return 0
  case "$b" in "$a"/*) return 0 ;; esac
  case "$a" in "$b"/*) return 0 ;; esac
  return 1
}

# Returns success if a file is inside one of the paths on stdin.
file_in_paths() {
  local file="$1" path
  while read -r path; do
    [ -z "$path" ] && continue
    if [ "${file%/}" = "${path%/}" ]; then return 0; fi
    case "$file" in "${path%/}"/*) return 0 ;; esac
  done
  return 1
}

# Marks a step as done ("- [x]") or not done ("- [ ]") in the plan.
mark_step() {
  local id="$1" state="$2" re
  re="$(step_regex "$id")"
  if [ "$state" = "done" ]; then
    sed -i -E "s/^- \[ \] $re /- [x] $id /" "$PLAN"
  else
    sed -i -E "s/^- \[x\] $re /- [ ] $id /" "$PLAN"
  fi
}

# Adds a line to the section "Log" of the plan.
plan_log() {
  printf -- '- %s: %s\n' "$(date +%F)" "$1" >> "$PLAN"
}
