#!/usr/bin/env bash
# Extracts the text layer and the OCR text of each page of PDF sources, and writes progress lines.
#
# Usage: source-map.sh <output folder> <log> <pdf>...
#
# For each PDF <name>.pdf, the script writes:
#   <output folder>/<name>.text.txt   the text layer (pdftotext -layout)
#   <output folder>/<name>.ocr.txt    the OCR text, with a line "=== <name> page <n>" before each page
# It writes "PROGRESS <done> <total> <name> p<n>" to <log> after each page, then "DONE" or "FAIL <reason>".
# Watch the log with progress.sh. The OCR languages are English and French (tesseract -l eng+fra).
# Needs pdfinfo, pdftotext, pdftoppm (poppler-utils), and tesseract. Without them, run the script with
# `nix shell nixpkgs#poppler-utils nixpkgs#tesseract -c <this script> ...`.

set -uo pipefail

out="${1:-}" log="${2:-}"
[ -n "$out" ] && [ -n "$log" ] && [ $# -ge 3 ] || { echo "Usage: source-map.sh <output folder> <log> <pdf>..." >&2; exit 2; }
shift 2
: > "$log"
for tool in pdfinfo pdftotext pdftoppm tesseract; do
  command -v "$tool" >/dev/null 2>&1 || { echo "FAIL $tool is missing" >> "$log"; exit 1; }
done
mkdir -p "$out"
img="$(mktemp -d)"
trap 'rm -rf "$img"' EXIT

total=0
for pdf in "$@"; do
  n=$(pdfinfo "$pdf" 2>/dev/null | awk '/^Pages:/ { print $2 }')
  [ -n "$n" ] || { echo "FAIL cannot read $pdf" >> "$log"; exit 1; }
  total=$(( total + n ))
done

done_pages=0
for pdf in "$@"; do
  name="$(basename "$pdf" .pdf)"
  pdftotext -layout "$pdf" "$out/$name.text.txt" || { echo "FAIL pdftotext $name" >> "$log"; exit 1; }
  pages=$(pdfinfo "$pdf" | awk '/^Pages:/ { print $2 }')
  : > "$out/$name.ocr.txt"
  for (( p = 1; p <= pages; p++ )); do
    rm -f "$img"/*.png
    pdftoppm -r 150 -gray -png -f "$p" -l "$p" "$pdf" "$img/page" || { echo "FAIL pdftoppm $name page $p" >> "$log"; exit 1; }
    echo "=== $name page $p" >> "$out/$name.ocr.txt"
    tesseract "$(ls "$img"/*.png | head -n 1)" - -l eng+fra 2>/dev/null >> "$out/$name.ocr.txt"
    done_pages=$(( done_pages + 1 ))
    echo "PROGRESS $done_pages $total $name p$p" >> "$log"
  done
done
echo "DONE" >> "$log"
