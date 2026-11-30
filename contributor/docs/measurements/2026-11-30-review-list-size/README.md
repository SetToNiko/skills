# Measurement: the size of a review rule list

- Date: 2026-11-30
- Question: how many `review` rules can one review subagent apply without misses?
- Method of the user: one test file with 24 known violations, lists of 24, 50, 75, 100, and 150 `review` rules, 3 runs for each size.

## Method

1. `Trainers.kt`: a Kotlin and Compose file of 210 lines with 24 planted violations of `review` rules: 8 Kotlin, 8 Android, and 8 Compose rules. `answer-key.tsv` gives the rule and the line of each violation. The subagents did not see the key.
2. The 150 `review` rules of the catalogs `kotlin`, `android`, and `compose` (skill commit `af75d65`). Each list has the 24 rules of the key, plus other rules of the 150, in a mixed order. The rule lines are complete, with the level and the source.
3. 15 `general-purpose` subagents (Claude Opus 5.5), with the same task: "Report each place where the code breaks a rule of the list", in the format `<rule> | <line> | <reason>`.
4. `score.sh`: a finding is a hit when it names the rule of the key and a line within 3 lines of the key line. The script lists each other finding. A person judges the other findings.

## Result

| Rules | Hits (3 runs) | Misses | Other findings per run |
|---|---|---|---|
| 24 | 24, 24, 24 | 0 | 0 |
| 50 | 24, 24, 24 | 0 | 3 |
| 75 | 24, 24, 24 | 0 | 4 to 5 |
| 100 | 24, 24, 24 | 0 | 1 to 2 |
| 150 | 23, 23, 24 | 2 | 4 to 7 |

- The 2 misses at 150 rules: `android/braces-required` (line 98) and `compose/saveable-config-change` (line 193).
- The other findings: no clearly wrong finding. Most are real problems that the test file did not plant on purpose. Examples: `kotlin/higher-order-loops` on line 98 (a loop that `sumOf` can replace), `android/layer-coroutines` on line 34 (a DAO without `suspend` or `Flow`), and `android/kdoc-public` on line 50. Some are debatable, for example `kotlin/inline-value-class` for an id of type `Long`.
- The other findings come only from rules in the list. A longer list finds more real problems.

## Limits

- One file of 210 lines, one model, and clear violations. A real project has more files and more subtle violations. The recall there can be lower.
- The result shows a trend, not an exact limit: no miss up to 100 rules, and the first misses at 150 rules.

## Use in the skill

- The limit of 25 `review` rules for each facet file is safe. It is not the point where the quality drops.
- A review subagent can take the `review` rules of one whole catalog (for example Kotlin, 64 rules).
