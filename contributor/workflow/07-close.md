# Close

Back to `kit:SKILL.md`, section 5.

The user is the maintainer. The user merges, or tells you to merge.

## 1. Merge

Ask the user how the merge occurs, if you do not know:
- **I merge it** (on the platform or locally): wait until the user tells you that the merge is complete.
- **You merge it locally**: merge `contrib/<slug>` into the base branch in the format that `commits.md` gives (fast-forward, merge commit, or squash). Do this in the main checkout only if it has no uncommitted changes. If it has changes, tell the user, and stop.

Then check that the base branch has the work: `git merge-base --is-ancestor contrib/<slug> <base branch>`, or for a squash merge, the diff of the plan in the base branch.

## 2. Clean up

After the merge, do these steps in order:
1. Remove the feature worktree: `git worktree remove <worktree>`. Remove the local branch `contrib/<slug>`. Remove the remote branch only if the user approves it.
2. If step worktrees remain from parallel mode, run `kit:scripts/wave-clean.sh --plan <plan> <step ids>`.
3. Set the plan "Status" to `done`. Add "merged" to the log. Keep the plan file as history. In `INDEX.md`, change the line of the plan to the status `done`.
4. **Issue:** after the merge, check the "Done when" criteria of each issue of the plan. If they are true, move the issue to Done, as the field "Status changes" of `tools.md` allows. If that field does not allow it, ask the user. Update the text of each issue to the merged code. Use the tracker connector, or `gh`.
5. **Drift-check commit:** pull or fetch the base branch if the user agrees. Write `git rev-parse <base branch>` into "Checked at commit" in `details.md`.

## 3. Next

Ask the user:
- **Propose new work**: go to `kit:workflow/03-propose.md`.
- **Stop for now**

When the user stops, give a summary of 3 lines or fewer: what the plan delivered, the issues that it created, and the open plans.
