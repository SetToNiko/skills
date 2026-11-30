# Measurement: the amount of code for one review subagent

- Date: 2026-11-30
- Question: how much code can one review subagent check with one facet file of rules, without misses?
- Method of the user: the test file of `../2026-11-30-review-list-size/` among the real files of a project. Sizes of 500, 1,500, and 3,000 lines, with the list of 24 rules, and 3 runs for each size.

## Method

1. The code: the test file `Trainers.kt` (210 lines, 24 planted violations, key in `../2026-11-30-review-list-size/answer-key.tsv`), in the middle of a list of real Kotlin files. The real files are the files that the user wrote most of, in the project `BdeB-Org/a26-420-5gm-bb-tp2-group-8` (38 files, 2,874 lines). `files-<size>.txt` gives each list: 595, 1,536, and 3,012 lines.
2. The rules: the list of 24 rules of the first measurement (the size of one facet file).
3. 9 `general-purpose` subagents (Claude Opus 5.5), with the finding format `<rule> | <file> | <line> | <reason>`.
4. `score2.sh`: a hit names the rule of the key, the file `Trainers.kt`, and a line within 3 lines of the key line. The script lists the findings in the real files. A person judges them.

## Result

| Code | Planted found (3 runs) | Findings in the real files |
|---|---|---|
| 595 lines | 24, 24, 24 | 0, 0, 1 |
| 1,536 lines | 24, 24, 24 | 4, 3, 3 |
| 3,012 lines | 24, 24, 24 | 11, 9, 12 |

- All 9 runs found all 24 planted violations. The amount of code up to 3,000 lines had no effect on them.
- The real files have 12 different findings. All are correct by the letter of their rules. Some are debatable, for example a `forEach` that emits Compose items, or the parameter order of a private helper.
- The real findings vary from run to run at each size. One run at 3,000 lines found 9 of the 12. The finding `compose/unit-noun` in `Button.kt` was in each list, but only 1 of the 3 runs at 595 lines found it. Marginal rules ("prefer", `recommended`) give different answers from run to run.

## Limits

- The planted violations are clear. The real ones are often marginal. One model, one project of about 3,000 lines.

## Use in the skill

- One review subagent can take one facet file of rules and up to 3,000 lines of code, the largest tested size. A larger project is split into parts of at most 3,000 lines.
- A smaller part does not make the marginal findings stable. A report must not present one run as a complete list of the marginal findings.

## One run or two runs

The reference is the set of all findings of the 3 runs together. The true total is not known.

| Code | One run (average) | Two runs merged (average) |
|---|---|---|
| 1,536 lines (4 findings) | 3.3 of 4 (83%) | 3.7 of 4 (92%) |
| 3,012 lines (12 findings) | 10.7 of 12 (89%) | 12 of 12 (100%) |

A second run adds about 10 percentage points on the marginal findings, at double cost (one run on 3,000 lines used about 117,000 tokens). It adds nothing on the clear violations. The user selected one run by default, with an option for two runs in the Plan step.
