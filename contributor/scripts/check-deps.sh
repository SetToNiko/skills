#!/usr/bin/env bash
# Checks the tools that the skill needs on this machine. The skill runs it at the start of each session.
#
# Usage: check-deps.sh
#
# Output: one line for each missing tool, then a result line:
#   MISSING REQUIRED <tool>: <reason>
#   MISSING OPTIONAL <tool>: <reason>
#   OK | OK (optional tools missing) | STOP
# Exit codes:
#   0  all required tools are present
#   1  a required tool is missing. Tell the user how to install it, and wait.
# A tool with a nix fallback counts as present when `nix` is present (the workflow files use `nix shell` or `nix run`).
# The script does not check skills. The session checks them against its list of available skills.

set -uo pipefail

has() { command -v "$1" >/dev/null 2>&1; }
missing_required=0
missing_optional=0

# name | nix fallback (yes or no) | reason
required=(
  "git|no|reads the project history, compares branches, and keeps the notes repo"
  "bash|no|runs the scripts of the skill"
  "rg|no|searches the project for features and TODO comments"
  "awk|no|reads the plan and the contract in the scripts"
  "sed|no|reads the plan and the contract in the scripts"
  "realpath|no|finds the notes folder of a plan"
  "python3|yes|runs the STE linter of the asd-ste100 skill"
)
optional=(
  "pdfinfo|yes|counts the pages of a PDF source for the progress bar"
  "pdftotext|yes|reads the text of a PDF source (course notes, a syllabus)"
  "pdftoppm|yes|makes page images of a PDF source for OCR"
  "tesseract|yes|reads the code in the images of a PDF source (OCR)"
  "gh|no|reads and opens GitHub pull requests and issues"
)

check() {
  local kind="$1" entry="$2" name fallback reason
  IFS='|' read -r name fallback reason <<< "$entry"
  if has "$name"; then return; fi
  if [ "$fallback" = "yes" ] && has nix; then return; fi
  echo "MISSING $kind $name: $reason"
  if [ "$kind" = "REQUIRED" ]; then missing_required=$((missing_required + 1)); else missing_optional=$((missing_optional + 1)); fi
}

for entry in "${required[@]}"; do check REQUIRED "$entry"; done
for entry in "${optional[@]}"; do check OPTIONAL "$entry"; done

if [ "$missing_required" -gt 0 ]; then
  echo "STOP"
  exit 1
elif [ "$missing_optional" -gt 0 ]; then
  echo "OK (optional tools missing)"
else
  echo "OK"
fi
exit 0
