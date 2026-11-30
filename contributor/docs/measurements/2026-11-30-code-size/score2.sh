#!/usr/bin/env bash
# Scores the code-size runs. Lines: "<rule> | <file> | <line> | <reason>". Hits count only in Trainers.kt.
K="$1"
printf 'run\tfound/24\tother in Trainers.kt\tfindings in real files\n'
for f in $(ls "$K"/results2/*.txt | sort -V); do
  run=$(basename "$f" .txt)
  awk -F'|' -v key="$K/answer-key.tsv" -v run="$run" '
    BEGIN { while ((getline l < key) > 0) { split(l, a, "\t"); rule[a[1]] = a[2] } }
    {
      r = $1; gsub(/[ `]/, "", r); file = $2; gsub(/ /, "", file); ln = $3 + 0
      if (r == "" || r == "none") next
      if (file == "Trainers.kt") {
        if (r in rule && ln >= rule[r] - 3 && ln <= rule[r] + 3) hit[r] = 1; else { tother++; print run " T " r " " ln > "/dev/stderr" }
      } else { real++; print run " R " r " " file ":" ln > "/dev/stderr" }
    }
    END { n = 0; for (r in hit) n++; printf "%s\t%d\t%d\t%d\n", run, n, tother + 0, real + 0 }
  ' "$f"
done
