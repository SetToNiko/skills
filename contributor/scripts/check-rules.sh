#!/usr/bin/env bash
# Checks the rule facets of a catalog, or runs their violation regexes on a project.
#
# Usage:
#   check-rules.sh --check <catalog folder>
#   check-rules.sh <catalog folder> <project root> [<since commit>] [--facet <name>]... [--max <n>]
#
# --check: parses style.md, organization.md, practices.md, and tools.md of the folder (the files that exist).
#   It checks the line format, the level, the check, the status of a tool, the unique ids, the regexes,
#   and the limit of 25 rules with "Check: review" in each file. It exits with 1 if it finds an error.
# Without --check: runs each "Check: violation" regex of the rule files on the project.
#   The files to read come from the sections "## Files" and "## Exclude" of features.md in the same folder.
#   With <since commit>, only the files that changed between that commit and HEAD.
#   --facet limits the run to one facet (style, organization, or practices). It can repeat.
#   --max gives the number of hits to print for each rule (default 10).
#   --files <list file> reads only the files of the list (one path relative to the project root on
#   each line, or the output of user-files.sh). It replaces <since commit>.
#   Output: one line for each hit, separated by tabs:
#     <catalog>/<id> <level> <path:line> <text of the line>
#   and one last line: "<n> hits for <m> rules".
# The catalog format is in catalog/FORMAT.md. The script needs ripgrep (rg).
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }
command -v rg >/dev/null || die "ripgrep (rg) is not installed."

check="no"
if [[ "${1:-}" == "--check" ]]; then check="yes"; shift; fi
folder="${1:-}"
[[ -d "$folder" ]] || die "Give a catalog folder. Example: check-rules.sh catalog/kotlin ."
folder=$(realpath "$folder")
name=$(basename "$folder")
shift

# Parses one rule file into lines: id<TAB>level<TAB>kind<TAB>regex<TAB>line number<TAB>overrides
# kind is violation, tool, or review. A bad line gives: BAD<TAB>line number<TAB>message
parse_rules() {
  awk '
    /^- `/ {
      line = $0
      if (match(line, /^- `[a-z0-9-]+` /) == 0) { printf "BAD\t%d\tthe line does not start with - `<id>` \n", NR; next }
      id = substr(line, 4, RLENGTH - 5)
      if (match(line, /\. Level: (required|recommended)\. /) == 0) { printf "BAD\t%d\tno \". Level: required.\" or \". Level: recommended.\"\n", NR; next }
      level = substr(line, RSTART + 9, RLENGTH - 11)
      if (index(line, ". Source: [") == 0) { printf "BAD\t%d\tno \". Source: [\"\n", NR; next }
      ov = ""
      if (match(line, /Overrides: [a-z0-9-]+\/[a-z0-9-]+\./)) { ov = substr(line, RSTART + 11, RLENGTH - 12) }
      c = index(line, " Check: ")
      if (c == 0) { printf "BAD\t%d\tno \" Check: \"\n", NR; next }
      chk = substr(line, c + 8)
      if (chk == "review") { printf "%s\t%s\treview\t\t%d\t%s\n", id, level, NR, ov; next }
      if (chk ~ /^violation `.*`$/) { printf "%s\t%s\tviolation\t%s\t%d\t%s\n", id, level, substr(chk, 12, length(chk) - 12), NR, ov; next }
      if (chk ~ /^tool `.*`$/) { printf "%s\t%s\ttool\t%s\t%d\t%s\n", id, level, substr(chk, 7, length(chk) - 7), NR, ov; next }
      printf "BAD\t%d\tthe check is not review, violation `<regex>`, or tool `<command>`, and it must end the line\n", NR
    }
  ' "$1"
}

# Parses tools.md into lines: id<TAB>line number. A bad line gives: BAD<TAB>line number<TAB>message
parse_tools() {
  awk '
    /^- `/ {
      line = $0
      if (match(line, /^- `[a-z0-9-]+` /) == 0) { printf "BAD\t%d\tthe line does not start with - `<id>` \n", NR; next }
      id = substr(line, 4, RLENGTH - 5)
      if (match(line, /\. Status: (official|documented|community)\. /) == 0) { printf "BAD\t%d\tno \". Status: official|documented|community.\"\n", NR; next }
      n = split("Use: |Command: |Config: |Checks: |Source: [", need, "|")
      for (i = 1; i <= n; i++) if (index(line, need[i]) == 0) { printf "BAD\t%d\tno \"%s\"\n", NR, need[i]; bad = 1; break }
      if (bad) { bad = 0; next }
      printf "%s\t%d\n", id, NR
    }
  ' "$1"
}

regex_ok() {
  local code=0 out
  out=$(printf 'x\n' | rg -e "$1" 2>&1 >/dev/null) || code=$?
  [[ "$code" -lt 2 ]] || { echo "${out%%$'\n'*}"; return 1; }
}

if [[ "$check" == "yes" ]]; then
  errors=0 total=0
  declare -A seen=()
  for facet in style organization practices; do
    f="$folder/$facet.md"
    [[ -f "$f" ]] || continue
    reviews=0 count=0
    while IFS=$'\t' read -r id level kind regex nr ov; do
      if [[ "$id" == "BAD" ]]; then echo "$f:$level: $kind"; errors=1; continue; fi
      count=$((count + 1))
      if [[ -n "${seen[$id]:-}" ]]; then echo "$f:$nr: the id \"$id\" is also in ${seen[$id]}."; errors=1; fi
      seen[$id]="$facet.md:$nr"
      [[ "$kind" == "review" ]] && reviews=$((reviews + 1))
      if [[ "$kind" == "violation" ]] && ! msg=$(regex_ok "$regex"); then
        echo "$f:$nr: the regex of \"$id\" does not compile: $msg"; errors=1
      fi
    done < <(parse_rules "$f")
    if [[ "$reviews" -gt 25 ]]; then echo "$f: $reviews rules with \"Check: review\". The limit is 25."; errors=1; fi
    total=$((total + count))
  done
  if [[ -f "$folder/tools.md" ]]; then
    declare -A tseen=()
    while IFS=$'\t' read -r id nr msg; do
      if [[ "$id" == "BAD" ]]; then echo "$folder/tools.md:$nr: $msg"; errors=1; continue; fi
      if [[ -n "${tseen[$id]:-}" ]]; then echo "$folder/tools.md:$nr: the tool id \"$id\" is also on line ${tseen[$id]}."; errors=1; fi
      tseen[$id]=$nr
    done < <(parse_tools "$folder/tools.md")
  fi
  [[ "$errors" -eq 0 ]] && echo "$folder: rules OK ($total rules)"
  exit "$errors"
fi

root="${1:-}"
[[ -d "$root" ]] || die "Give the project root. Example: check-rules.sh catalog/kotlin ."
shift
since="" max=10 facets=() list=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --facet) facets+=("$2"); shift 2 ;;
    --max) max="$2"; shift 2 ;;
    --files) list="$(realpath "$2")"; shift 2 ;;
    *) [[ -z "$since" ]] || die "Unknown argument: $1"; since="$1"; shift ;;
  esac
done
[[ ${#facets[@]} -gt 0 ]] || facets=(style organization practices)

features="$folder/features.md"
[[ -f "$features" ]] || die "$features does not exist. It gives the files to read."
# shellcheck disable=SC2016 # The backticks are literal Markdown.
mapfile -t globs_list < <(sed -n '/^## Files/,/^## /p' "$features" | grep -o '`[^`]*`' | tr -d '`' || true)
# shellcheck disable=SC2016 # The backticks are literal Markdown.
mapfile -t excludes_list < <(sed -n '/^## Exclude/,/^## /p' "$features" | grep -o '`[^`]*`' | tr -d '`' || true)
[[ ${#globs_list[@]} -gt 0 ]] || die "$features has no glob in the section \"## Files\"."
glob_args=()
for g in "${globs_list[@]}"; do glob_args+=(--glob "$g"); done
for g in "${excludes_list[@]}"; do [[ -n "$g" ]] && glob_args+=(--glob "!$g"); done

targets=(.)
if [[ -n "$list" ]]; then
  # A line of user-files.sh has the path in its last field. The summary line has no path.
  mapfile -t targets < <(awk -F'\t' 'NF >= 3 { print $3; next } NF == 1 && $1 !~ / files, / { print $1 }' "$list")
  [[ ${#targets[@]} -gt 0 ]] || { echo "0 hits for 0 rules"; exit 0; }
elif [[ -n "$since" ]]; then
  targets=()
  while read -r f; do
    keep="no"
    for g in "${globs_list[@]}"; do
      # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
      [[ "$(basename "$f")" == $g ]] && keep="yes"
    done
    for g in "${excludes_list[@]}"; do
      # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
      [[ -n "$g" && "$(basename "$f")" == $g ]] && keep="no"
    done
    [[ "$keep" == "yes" ]] && targets+=("$f")
  done < <(git -C "$root" diff --name-only --diff-filter=AM "$since" HEAD)
  [[ ${#targets[@]} -gt 0 ]] || { echo "0 hits for 0 rules"; exit 0; }
fi

cd "$root"
hits=0 rules_hit=0
for facet in "${facets[@]}"; do
  f="$folder/$facet.md"
  [[ -f "$f" ]] || continue
  while IFS=$'\t' read -r id level kind regex nr ov; do
    [[ "$id" == "BAD" ]] && die "$f:$level: $kind. Run check-rules.sh --check $folder."
    [[ "$kind" == "violation" ]] || continue
    out=$(rg --no-heading --with-filename --line-number --no-messages "${glob_args[@]}" -e "$regex" -- "${targets[@]}" 2>/dev/null || true)
    [[ -z "$out" ]] && continue
    n=$(wc -l <<< "$out")
    hits=$((hits + n)); rules_hit=$((rules_hit + 1))
    head -n "$max" <<< "$out" | while IFS= read -r m; do
      loc=$(cut -d: -f1,2 <<< "$m"); text=$(cut -d: -f3- <<< "$m")
      printf '%s/%s\t%s\t%s\t%s\n' "$name" "$id" "$level" "${loc#./}" "$(sed 's/^[[:space:]]*//' <<< "$text" | cut -c1-120)"
    done
    [[ "$n" -gt "$max" ]] && printf '%s/%s\t%s\t...\t%d more hits\n' "$name" "$id" "$level" $((n - max))
  done < <(parse_rules "$f")
done
echo "$hits hits for $rules_hit rules"
