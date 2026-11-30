# Close

Back to `kit:SKILL.md`, section 5.

The user is the maintainer. The user merges, or tells you to merge. The values `<feature branch>`, `<base branch>`, and `<work folder>` come from the plan header.

## 1. Merge

Ask the user how the merge occurs, if you do not know:
- **I merge it** (on the platform or locally): wait until the user tells you that the merge is complete.
- **You merge it locally**: merge `<feature branch>` into `<base branch>` in the format that `commits.md` gives (fast-forward, merge commit, or squash). Do this in the main checkout only if it has no uncommitted changes. If it has changes, tell the user, and stop.

Then check that the base branch has the work. Run `git fetch origin <base branch>`, then `git merge-base --is-ancestor <feature branch> origin/<base branch>`. For a squash merge, find the diff of the plan in the base branch.

## 2. Clean up

After the merge, do these steps in order:
1. **Branches and folders:**
   - "Location: worktree": remove the worktree (`git worktree remove <work folder>`) and the local branch (`git branch -d <feature branch>`).
   - "Location: checkout": the feature branch is the branch of the checkout of the user. Do not switch it or remove it. Give the user these commands: `git switch <base branch>`, `git pull --ff-only`, `git branch -d <feature branch>`.

   Remove the remote branch only if the user approves it.
2. If step worktrees remain from parallel mode, run `kit:scripts/wave-clean.sh --plan <plan> <step ids>`.
3. **Issues:** check the "Done when" criteria of each issue of the plan, and the rules of `details.md`, section "Definition of Done".
   - If the tracker can show a rule (for example a comment with a test note, or a review), read the tracker. If the tracker does not agree with the answer of the user, tell the user before you change a status.
   - If all criteria are true, move the issue to Done, as the field "Status changes" of `tools.md` allows. If that field does not allow it, ask the user.
   - Update the text of each issue to the merged code. Use the tracker connector, or `gh`.
4. **New issues and open questions:** find each item of the plan section "New issues" with the status `proposed`. Also find each question in the plan log that the user did not answer. Ask the user about them as `kit:workflow/04-plan.md`, section 5 says (**Create**, **Keep local**, or **Reject**). Write each answer into the plan.
5. **Notes:** update the notes for the changes of the plan.
   - `architecture.md`: new modules, folders, files, and public symbols, the data flow, and new dependencies.
   - `code-style.md`: new conventions and the rules that the user gave during the plan.
   - The language files: the features and the APIs that the user approved during the plan.
6. **Drift-check commit:** run `git fetch origin <base branch>`. Write `git rev-parse origin/<base branch>` into "Checked at commit" in `details.md`. If the repository has no remote, use `git rev-parse <base branch>`. Do this step only after step 5.
7. **Plan:** set the plan "Status" to `done`. Add "merged" and "notes updated" to the log. Keep the plan file as history. In `INDEX.md`, change the line of the plan to the status `done`. Update the line `Session state:`.

## 3. Next

Ask the user:
- **Propose new work**: go to `kit:workflow/03-propose.md`.
- **Stop for now**

When the user stops, give a summary of 3 lines or fewer: what the plan delivered, the issues that it created, and the open plans.
