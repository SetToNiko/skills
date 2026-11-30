#!/usr/bin/env bash
# Finds the features of a catalog in a project.
#
# Usage:
#   detect-features.sh <catalog> <project root> [<since commit>]
#   detect-features.sh --check <catalog>
# <catalog> is a catalog folder (catalog/kotlin) or its features.md file.
#
# Output of a detection: one line for each feature with one or more matches, separated by tabs:
#   <tier> <id> <name> <number of matching lines> <first match as path:line>
# With <since commit>, the script reads only the files that changed between that commit and HEAD.
# --check parses features.md and compiles each regex. For a folder, it also runs check-rules.sh --check
# on the other facets. It prints each error and exits with 1 if it finds an error.
#
# The detection does not read the files that match a glob of the optional section "## Exclude".
# The catalog format is in catalog/FORMAT.md. The script needs ripgrep (rg).
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }
command -v rg >/dev/null || die "ripgrep (rg) is not installed."

check="no"
if [[ "${1:-}" == "--check" ]]; then check="yes"; shift; fi
catalog="${1:-}"
folder=""
if [[ -d "$catalog" ]]; then folder=$(realpath "$catalog"); catalog="$catalog/features.md"; fi
[[ -f "$catalog" ]] || die "Give a catalog folder or its features.md. Example: detect-features.sh catalog/rust ."
catalog=$(realpath "$catalog")

# Parse the catalog into lines: tier<TAB>id<TAB>name<TAB>regex<TAB>line number
parse() {
  awk '
    /^## Basic/        { tier = "basic"; next }
    /^## Intermediate/ { tier = "intermediate"; next }
    /^## Advanced/     { tier = "advanced"; next }
    /^## /             { tier = ""; next }
    tier != "" && /^- `/ {
      line = $0
      if (match(line, /^- `[a-z0-9-]+` /) == 0) { printf "BAD\t%d\tthe line does not start with - `<id>` \n", NR; next }
      id = substr(line, 4, RLENGTH - 5)
      rest = substr(line, RLENGTH + 1)
      d = index(rest, ". Detect: ")
      if (d == 0) { printf "BAD\t%d\tthe line has no \". Detect: \"\n", NR; next }
      name = substr(rest, 1, d - 1)
      det = substr(rest, d + 10)
      if (det == "none") { regex = "" }
      else if (det ~ /^`.*`$/) { regex = substr(det, 2, length(det) - 2) }
      else { printf "BAD\t%d\tthe regex is not in backticks, and it is not \"none\"\n", NR; next }
      printf "%s\t%s\t%s\t%s\t%d\n", tier, id, name, regex, NR
    }
  ' "$catalog"
}

# shellcheck disable=SC2016 # The backticks are literal Markdown.
globs() {
  sed -n '/^## Files/,/^## /p' "$catalog" | grep -o '`[^`]*`' | tr -d '`' || true
}

# The optional section "## Exclude" gives globs of file names that the detection does not read.
# shellcheck disable=SC2016 # The backticks are literal Markdown.
excludes() {
  sed -n '/^## Exclude/,/^## /p' "$catalog" | grep -o '`[^`]*`' | tr -d '`' || true
}

if [[ "$check" == "yes" ]]; then
  errors=0
  [[ -n "$(globs)" ]] || { echo "$catalog: the section \"## Files\" has no glob."; errors=1; }
  declare -A seen=()
  count=0
  while IFS=$'\t' read -r tier id name regex nr; do
    if [[ "$tier" == "BAD" ]]; then echo "$catalog:$id: $name"; errors=1; continue; fi
    count=$((count + 1))
    if [[ -n "${seen[$id]:-}" ]]; then echo "$catalog:$nr: the id \"$id\" is also on line ${seen[$id]}."; errors=1; fi
    seen[$id]=$nr
    if [[ -n "$regex" ]]; then
      # rg exits with 1 for no match and with 2 for an error.
      code=0
      out=$(printf 'x\n' | rg -e "$regex" 2>&1 >/dev/null) || code=$?
      if [[ "$code" -ge 2 ]]; then
        echo "$catalog:$nr: the regex of \"$id\" does not compile: ${out%%$'\n'*}"
        errors=1
      fi
    fi
  done < <(parse)
  [[ "$count" -gt 0 ]] || { echo "$catalog: the catalog has no feature lines."; errors=1; }
  [[ "$errors" -eq 0 ]] && echo "$catalog: OK ($count features)"
  if [[ -n "$folder" ]]; then
    [[ -f "$folder/INDEX.md" ]] || { echo "$folder: INDEX.md is missing."; errors=1; }
    "$(dirname "${BASH_SOURCE[0]}")/check-rules.sh" --check "$folder" || errors=1
  fi
  exit "$errors"
fi

root="${2:-}"
[[ -d "$root" ]] || die "Give the project root. Example: detect-features.sh catalog/rust ."
since="${3:-}"

glob_args=()
while read -r g; do glob_args+=(--glob "$g"); done < <(globs)
while read -r g; do glob_args+=(--glob "!$g"); done < <(excludes)
[[ ${#glob_args[@]} -gt 0 ]] || die "The catalog has no glob in the section \"## Files\"."

targets=(.)
if [[ -n "$since" ]]; then
  # ripgrep searches each file that it gets by name, also when the file does not match a glob.
  # Thus, keep only the changed files that match a glob of the catalog.
  mapfile -t globs_list < <(globs)
  mapfile -t excludes_list < <(excludes)
  targets=()
  while read -r f; do
    excluded="no"
    for g in "${excludes_list[@]}"; do
      # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
      if [[ "$(basename "$f")" == $g ]]; then excluded="yes"; break; fi
    done
    [[ "$excluded" == "yes" ]] && continue
    for g in "${globs_list[@]}"; do
      # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
      if [[ "$(basename "$f")" == $g ]]; then targets+=("$f"); break; fi
    done
  done < <(git -C "$root" diff --name-only --diff-filter=AM "$since" HEAD)
  [[ ${#targets[@]} -gt 0 ]] || exit 0
fi

cd "$root"
while IFS=$'\t' read -r tier id name regex nr; do
  [[ "$tier" == "BAD" ]] && die "$catalog:$id: $name. Run detect-features.sh --check $catalog."
  [[ -z "$regex" ]] && continue
  matches=$(rg --no-heading --with-filename --line-number --no-messages "${glob_args[@]}" -e "$regex" -- "${targets[@]}" 2>/dev/null || true)
  [[ -z "$matches" ]] && continue
  n=$(wc -l <<< "$matches")
  first=$(head -n1 <<< "$matches" | cut -d: -f1,2)
  first=${first#./}
  printf '%s\t%s\t%s\t%s\t%s\n' "$tier" "$id" "$name" "$n" "$first"
done < <(parse)
