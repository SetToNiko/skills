# Rules for parallel waves

Back to the file that sent you here.

These rules let several implementers change one feature at the same time without damage to the work of the other implementers. They come from `refactor-kit`, with changes. The scripts in `kit:scripts/` enforce the most important rules.

## 1. Terms

| Term | Meaning |
|---|---|
| **Coordinator** | The contributor session. It writes the plan, runs the scripts, and starts the implementers. Only the coordinator changes the plan. |
| **Implementer** | A subagent that does one step in its own step worktree (`kit:agents/implementer.md`). |
| **Wave** | A group of steps that run at the same time. Each step has a `Wave:` number. |
| **Feature worktree** | The worktree of the feature branch (the plan field "Feature branch"). Each merged step is one commit on this branch. Parallel mode needs "Location: worktree". |
| **Step worktree** | `<feature worktree>-steps/<step id>`, on the branch `contrib-step/<slug>/<step id>`. |

## 2. Wave rules

The plan must obey these rules. `wave-start.sh` checks rules 1 to 4.

1. In one wave, no two steps own the same file. A folder overlaps with each file in it.
2. Each step in a wave depends only on steps in earlier waves.
3. A wave has "Max subagents" steps or fewer.
4. Each path that a step owns is inside "Owns" of the contract.
5. A step owns its test files too. If two steps add tests to the same test file, put them in different waves.
6. A step that defines an interface comes in an earlier wave than the steps that use it.

**Do not run steps in parallel in these cases:**
- The steps change the same file. Make them separate waves, or merge them into one step.
- One step renames or moves code that another step uses.
- A step changes the build, the dependencies, or a shared configuration. Make it the only step in its wave.

A wave can have one step. If the code is strongly connected, give each step its own wave. Do not force parallel work.

## 3. Run a wave

1. Run `kit:scripts/wave-start.sh --plan <plan> <step ids>`. It makes the step worktrees.
2. Start one implementer for each step, all in ONE message, so that they run at the same time. Give each implementer the instructions of `kit:agents/implementer.md`, with its values.
3. When an implementer replies DONE, do nothing until all implementers of the wave replied.
4. When an implementer replies BLOCKED, read the reason:
   - **A feature that is not approved**, or **a boundary crossing**: ask the user (`kit:workflow/feature-walkthrough.md`, section "Later", or `kit:workflow/boundary-crossing.md`). Send the decision to the implementer with SendMessage.
   - **A question about the plan**: answer it from the plan and the notes, or ask the user. Send the answer to the implementer.
5. Run `kit:scripts/wave-merge.sh --plan <plan> <step ids>`. It checks, rebases, and merges each step, and runs the tests.
6. For each skipped step, read the reason. Send the implementer a message with the reason and ask it to correct the step. Then run `wave-merge.sh` again for that step.
7. Run `kit:scripts/wave-clean.sh --plan <plan> <step ids>`.
8. Show the user the progress in one line: "Wave 2 done: S3, S4 merged. Next: wave 3 (S5)."
