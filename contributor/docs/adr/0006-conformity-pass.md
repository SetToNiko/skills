# The conformity pass

A conformity pass compares the code of the user with the rule facets of the catalogs of the project (ADR 0005). It gives a report in the notes, and the user selects what happens to the findings. The pass changes no code.

The user selected this design on 2026-11-30, one decision at a time:

1. Entry: the work loop only. Propose offers the pass as a candidate, and the user can type it. A plan with "Kind" `conformity` decides the scope.
2. Code of other people is left out. A file belongs to the user when the user wrote most of its lines (`git blame`).
3. One review subagent gets one facet file of rules (at most 25 `review` rules) and at most 3,000 lines of code.
4. One run by default. The Plan step can select two runs for a thorough pass.
5. Accepted deviations: a list in `<notes>/conformity.md`. Passes and reviews skip these rules.
6. After the report, the user selects for each group of findings: a correction plan, a tracker issue, an accepted deviation, or nothing.

The flow is in `workflow/conformity.md`: a short plan, Run in place of Implement, Select in place of Review, then Close.

## Measurements

Two measurements gave the sizes of decision 3. They are in `docs/measurements/`.
- **Rule list size:** one file with 24 planted violations, lists of 24 to 150 `review` rules, 3 runs for each size. No miss up to 100 rules, and 2 misses in 72 at 150 rules.
- **Code size:** the same file among real project files, at 595, 1,536, and 3,012 lines. All runs found all planted violations. The marginal findings vary from run to run at each size. A second run finds about 10% more of them, at double cost.

Both used one model and one project. The results show trends, not exact limits.

## Considered Options

- A separate argument `/contributor conformity`: faster for a quick report, but a second entry point. The user selected the work loop only.
- Ownership by line (`git blame` of each finding): exact for shared files. The user selected ownership by file, which is simpler.
- One subagent for each catalog (up to 100 rules): fewer subagents. The user selected one subagent for each facet file, with more margin.
- Always two runs: more complete, at double cost each time.

## Consequences

- New scripts: `scripts/user-files.sh` lists the files of the user and makes the parts. `scripts/check-rules.sh --files` checks only these files.
- New template `templates/conformity.md`. The plan template has the field "Kind".
- The review (`workflow/06-review.md`) also skips the accepted deviations.
- A project of 3,000 lines with 3 catalogs needs 9 review subagents for one run.
