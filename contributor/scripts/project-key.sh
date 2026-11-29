#!/usr/bin/env bash
# Prints the project key and the notes folder of the project that contains the current folder.
# Output (one item on each line):
#   key=<owner>-<repo> or key=<root folder name>
#   root=<absolute path of the project root>
#   remote=<remote URL, or empty>
#   notes=<notes folder>
#   status=new | known | collision
# status=collision: a notes folder with this key exists, but its details.md records a different
# root and a different remote. The script then gives the first free key with a suffix (-2, -3, ...).
set -euo pipefail

BASE="${CONTRIBUTOR_HOME:-$HOME/.claude/contributor}/projects"

if root=$(git rev-parse --show-toplevel 2>/dev/null); then
  remote=$(git remote get-url origin 2>/dev/null || true)
  if [[ -z "$remote" ]]; then
    first=$(git remote | head -n1)
    [[ -n "$first" ]] && remote=$(git remote get-url "$first")
  fi
else
  root=$(pwd)
  remote=""
fi

key=""
if [[ -n "$remote" ]]; then
  # git@host:owner/repo.git, https://host/owner/repo(.git), ssh://git@host/owner/repo.git
  path=$(printf '%s' "$remote" | sed -E 's#^[a-z+]+://[^/]+/##; s#^[^@]+@[^:]+:##; s#\.git$##; s#/$##')
  owner=$(printf '%s' "$path" | awk -F/ '{print $(NF-1)}')
  repo=$(printf '%s' "$path" | awk -F/ '{print $NF}')
  [[ -n "$owner" && -n "$repo" ]] && key="$owner-$repo"
fi
[[ -z "$key" ]] && key=$(basename "$root")

# Read a field "- **Field:** value" from a details.md file.
field() { sed -n "s/^- \*\*$2:\*\* *//p" "$1" | head -n1 | tr -d '`'; }

status=new
candidate="$key"
n=1
while [[ -f "$BASE/$candidate/details.md" ]]; do
  d="$BASE/$candidate/details.md"
  if [[ "$(field "$d" 'Root')" == "$root" || ( -n "$remote" && "$(field "$d" 'Remote')" == "$remote" ) ]]; then
    status=known
    break
  fi
  status=collision
  n=$((n + 1))
  candidate="$key-$n"
done

printf 'key=%s\nroot=%s\nremote=%s\nnotes=%s\nstatus=%s\n' "$candidate" "$root" "$remote" "$BASE/$candidate" "$status"
