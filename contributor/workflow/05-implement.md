# Implement

Back to `kit:SKILL.md`, section 5.

You do the plan in your own worktree, or in the checkout of the user if the user selects it.

## 1. Select the location

Do this one time for each plan. If the field "Location" of the plan has a value (a return session), use it.

Ask the user where you write the code. Recommend `checkout` if the field "Commits" in `details.md` is `maintainer`:
- **worktree:** a separate folder and branch. The checkout of the user does not change. Do section 1a.
- **checkout:** the main checkout of the user, on its current branch. The user sees each change directly. Do section 1b.

Write the answer into the field "Location" of the plan. Then run the build and the tests of `details.md` one time, before the first step. This is the baseline. If a command fails, tell the user, and stop before the first step. Save the lint result as the baseline for "no new warnings".

### 1a. Make the feature worktree

The values come from the plan header.
1. Get the root of the main checkout: `git rev-parse --show-toplevel`.
2. The worktree path is `<parent of the root>/<root folder name>-contrib-<slug>`. Write it in the field "Worktree" of the plan.
3. Run `git worktree add -b <feature branch> <worktree path> <base branch>`.
4. Write `git -C <worktree path> rev-parse HEAD` into the field "Base commit" of the plan.
5. Do the setup that the project needs in the worktree, if `details.md` gives one (for example an install of the dependencies). Ask the user first if the setup downloads packages.
6. Add "worktree created" to the log of the plan.

If the worktree exists (a return session), use it. Do not make it again.

### 1b. Use the checkout

1. Do not make a worktree. Write the checkout root into "Worktree".
2. If the checkout is on the base branch, ask the user to make the feature branch: `git switch -c <feature branch>`. Do not switch the branch of the checkout yourself. If the user selects a different branch name, write it into "Feature branch".
3. Write `git rev-parse HEAD` into "Base commit". Thus the boundary check counts all commits of the plan. "Base branch" does not change.
4. Add "work in the checkout" to the log of the plan.

Rules for each step in the checkout:
- Stage only the files of the step. Never run `git add -A`. Stage them before you run the boundary check, because in the checkout it reads only committed and staged files.
- Tell the user one time: do not edit an owned file during a step without telling you. Otherwise the boundary check cannot separate the edits.
- If a step changes a file that has staged changes of the previous step, write the change without staging it. Tell the user to commit with `git commit` (not `git commit -a`) and not with an IDE dialog that selects all changes.

## 2. Single-agent mode

For each step that is not done, in order:
1. Read the step. Read the code that it changes.
2. Make the change, with its tests. Use only approved language features (`kit:SKILL.md`, section 1).
3. Run the check of the step. If the step changes the database schema or adds a migration, also run the migration on a copy of the local database of the user. Never run it on the database itself. Before the run, compare the columns of the old tables in the copy with the new definitions: the database can have columns from other branches. After the run, compare the row count of each changed table, and run the foreign key check of the database.
4. Run `kit:scripts/boundary-check.sh --plan <plan> --step <id>`. If it does not give "OK", stop and do `kit:workflow/boundary-crossing.md`.
5. Run the formatter and the linter of `details.md` on the changed files.
6. **Code review before the commit.** Stage the files of the step. Run the `code-review` skill on the staged diff, with the inputs of `kit:workflow/06-review.md`, section 1, step 5. Correct each finding, stage the correction, and run items 3 to 5 again. Record in the plan log each finding that you do not correct, with the reason. A finding outside the plan goes to "New issues" with the status `proposed`. Do not give a commit message before this item is done: the user must review code that is already reviewed.
7. **QA before the commit.** Do the QA of the step on the QA page (`kit:SKILL.md`, section 1, "QA page"). Give the commit message only when all QA items of the step are approved.
8. Make one commit, in the format of `commits.md`, with STE text. Then write the commit hash into the QA items of the step, and set its subtask to Done.
9. Mark the step as done in the plan (`- [x]`). Add "step <id> done" to the log.
10. Tell the user in one line: "S2 done: <subject>. Next: S3."

When the first step of an issue starts, move the issue to In Progress, as the field "Status changes" of `tools.md` allows. When a step changes a value that the issue text names, update the issue text, or propose the update.

When a step makes a screen look different from the design source of `tools.md`, look at the field "Sync". If it is "update the design too", update the design in the same step, and tell the user what changed. If it is "code only", tell the user about the difference. If the field "Sync" is empty, or `tools.md` has no section "Design source", ask the user one time. The options are **Code only** (the design does not change, and you tell the user about the difference) and **Update the design too**. Write the answer into `tools.md`.

A step can need changes that are only in the base branch, for example a column of another plan. Then merge the base branch into the feature branch before the step. Do not rebase a feature branch that is pushed. Run `git merge --no-commit --no-ff <base branch>`, resolve each conflict, and run the checks of the plan. The user makes the commit. Then write the base branch commit into the field "Base commit" of the plan, and record the reason in the log. Thus the boundary check does not count the files of the merge.

If the user asks for a change to a step that is staged and not committed:
1. Change the code, and stage it with the step.
2. If the change replaces a decision, record it in `decisions.md`. Update the step text in the plan.
3. Run items 3 to 6 again.

If the user puts a change into the commit of another step, add its files to the Owns of that step. Record it in the plan log.

## 3. Parallel mode

Do `kit:reference/parallel-rules.md`, section 3, for each wave, in the order of the wave numbers.

## 4. After the last step

1. Run all tests of the project in the work folder (`details.md`, "Test (all)").
2. Run `kit:scripts/boundary-check.sh --plan <plan>` (without `--step`).
3. Set "Status" to `review`.
4. Go to `kit:workflow/06-review.md`.
