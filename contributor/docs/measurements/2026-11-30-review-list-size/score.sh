#!/usr/bin/env bash
# Scores the review runs against the answer key.
# Usage: score.sh <key dir>. Reads <key dir>/results/<size>-<run>.txt (lines "<rule> | <line> | <reason>").
K="$1"
printf 'run\tfound/24\tother findings\n'
for f in $(ls "$K"/results/*.txt | sort -V); do
  run=$(basename "$f" .txt)
  awk -F'|' -v key="$K/answer-key.tsv" '
    BEGIN { while ((getline l < key) > 0) { split(l, a, "\t"); rule[a[1]] = a[2] } }
    {
      r = $1; gsub(/[ `]/, "", r); ln = $2 + 0
      if (r in rule && ln >= rule[r] - 3 && ln <= rule[r] + 3) { hit[r] = 1 } else if (r != "" && r != "none") { other++; print r " " ln > "/dev/stderr" }
    }
    END { n = 0; for (r in hit) n++; printf "%s\t%d\t%d\n", FILENAME, n, other + 0 }
  ' "$f" | sed "s|$f|$run|"
done
