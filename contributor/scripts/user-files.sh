#!/usr/bin/env bash
# Lists the source files that the user wrote most of, and splits them into parts for review subagents.
#
# Usage: user-files.sh <project root> --authors <name>[|<name>...] [--max-lines <n>] <catalog folder>...
#
# A file belongs to the user when more than half of its lines have an author of --authors (git blame).
# --authors: the git author names of the user, separated by "|", for example "niko|Nikola Kisiov".
# The files come from the sections "## Files" and "## Exclude" of features.md in each catalog folder.
# --max-lines: the maximum number of lines in one part (default 3000). A larger file is a part alone.
# Output: one line for each file of the user, separated by tabs:
#   <part number> <number of lines> <path relative to the project root>
# and one last line: "<n> files, <m> lines, <p> parts".
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }

root="${1:-}"
[[ -d "$root" ]] || die "Give the project root. Example: user-files.sh . --authors \"niko\" catalog/kotlin"
shift
authors="" max=3000 folders=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --authors) authors="$2"; shift 2 ;;
    --max-lines) max="$2"; shift 2 ;;
    *) [[ -d "$1" ]] || die "$1 is not a catalog folder."; folders+=("$(realpath "$1")"); shift ;;
  esac
done
[[ -n "$authors" ]] || die "Give the authors of the user with --authors."
[[ ${#folders[@]} -gt 0 ]] || die "Give one or more catalog folders."

includes=() excludes=()
for folder in "${folders[@]}"; do
  f="$folder/features.md"
  [[ -f "$f" ]] || die "$f does not exist."
  # shellcheck disable=SC2016 # The backticks are literal Markdown.
  while read -r g; do [[ -n "$g" ]] && includes+=("$g"); done < <(sed -n '/^## Files/,/^## /p' "$f" | grep -o '`[^`]*`' | tr -d '`' || true)
  # shellcheck disable=SC2016 # The backticks are literal Markdown.
  while read -r g; do [[ -n "$g" ]] && excludes+=("$g"); done < <(sed -n '/^## Exclude/,/^## /p' "$f" | grep -o '`[^`]*`' | tr -d '`' || true)
done

cd "$root"
part=1 in_part=0 files=0 lines=0
while read -r path; do
  base=$(basename "$path")
  keep="no"
  for g in "${includes[@]}"; do
    # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
    [[ "$base" == $g ]] && keep="yes"
  done
  for g in "${excludes[@]}"; do
    # shellcheck disable=SC2053 # $g is a glob pattern on purpose.
    [[ "$base" == $g ]] && keep="no"
  done
  [[ "$keep" == "yes" ]] || continue
  total=$(wc -l < "$path")
  [[ "$total" -gt 0 ]] || continue
  own=$(git blame --line-porcelain -- "$path" 2>/dev/null | sed -n 's/^author //p' | grep -cxE "$authors" || true)
  [[ $((own * 2)) -gt "$total" ]] || continue
  if [[ "$in_part" -gt 0 && $((in_part + total)) -gt "$max" ]]; then part=$((part + 1)); in_part=0; fi
  in_part=$((in_part + total)); files=$((files + 1)); lines=$((lines + total))
  printf '%d\t%d\t%s\n' "$part" "$total" "$path"
done < <(git ls-files | sort)
[[ "$files" -gt 0 ]] || part=0
echo "$files files, $lines lines, $part parts"
