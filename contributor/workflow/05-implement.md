# Implement

Back to `kit:SKILL.md`, section 5.

You do the plan in your own worktree. The checkout of the user does not change.

## 1. Make the feature worktree

Do this one time for each plan. The values come from the plan header.
1. Get the root of the main checkout: `git rev-parse --show-toplevel`.
2. The worktree path is `<parent of the root>/<root folder name>-contrib-<slug>`. Write it in the field "Worktree" of the plan.
3. Run `git worktree add -b contrib/<slug> <worktree path> <base branch>`.
4. Do the setup that the project needs in the worktree, if `details.md` gives one (for example an install of the dependencies). Ask the user first if the setup downloads packages.
5. Add "worktree created" to the log of the plan.

If the worktree exists (a return session), use it. Do not make it again.

## 2. Single-agent mode

For each step that is not done, in order:
1. Read the step. Read the code that it changes.
2. Make the change, with its tests. Use only approved language features (`kit:SKILL.md`, section 1).
3. Run the check of the step.
4. Run `kit:scripts/boundary-check.sh --plan <plan> --step <id>`. If it does not give "OK", stop and do `kit:workflow/boundary-crossing.md`.
5. Run the formatter and the linter of `details.md` on the changed files.
6. Make one commit, in the format of `commits.md`, with STE text.
7. Mark the step as done in the plan (`- [x]`). Add "step <id> done" to the log.
8. Tell the user in one line: "S2 done: <subject>. Next: S3."

## 3. Parallel mode

Do `kit:reference/parallel-rules.md`, section 3, for each wave, in the order of the wave numbers.

## 4. After the last step

1. Run all tests of the project in the feature worktree (`details.md`, "Test (all)").
2. Run `kit:scripts/boundary-check.sh --plan <plan>` (without `--step`).
3. Set "Status" to `review`.
4. Go to `kit:workflow/06-review.md`.
