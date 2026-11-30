# Test mode

Back to `kit:SKILL.md`, section 0.

Test mode is for the development of this skill. It runs one phase of the skill on a real project, but it keeps all output in a sandbox. It publishes nothing. At the end, it gives a report about the skill, and it asks the user to delete or keep the sandbox.

## 1. Arguments

`/contributor test [<phase>]`

| Phase | What runs | Needs |
|---|---|---|
| `setup` (default) | Sections 2 and 3 of `kit:SKILL.md`: dependency check, notes, mode, then the onboarding of the mode (for contribute: discovery, decisions, summary, and permissions). Stop before the work loop. | Nothing |
| `drift` | The drift check (`kit:workflow/02-drift-check.md`). | Test notes |
| `walkthrough <language>` | The feature walk-through for one language. | Test notes |
| `propose` | The step "Propose". | Test notes |
| `plan` | The steps "Propose" and "Plan". | Test notes |
| `implement` | The steps "Propose" to "Implement". | Test notes |
| `review` | The steps "Propose" to "Review", without the hand-off actions that publish. | Test notes |
| `loop` | The drift check and the full work loop to "Close". Stop before the question "Next" (`kit:workflow/07-close.md`, section 3). | Test notes |
| `full` | Setup and the full work loop to "Close". Stop before the question "Next". | Nothing |
| `conformity` | The return steps, then a conformity pass (`kit:workflow/conformity.md`) to "Close". Tracker issues are not created: show their text. Stop before the question "Next". | Test notes |

"Test notes" are the notes of an earlier test run that the user kept. If they do not exist, tell the user, and run `setup` first.

If test notes exist and the phase is `setup` or `full`, ask the user:
- **Back up the notes and onboard again:** move `<notes>` to `<notes>.bak-<date>`. Then run the phase.
- **Stop.**

If the phase is not in the table, show the table and ask the user to select a phase.

## 2. The sandbox

Sandbox folder: `~/contributor-skill/test/`. Tell the user the path at the start.

Make these changes to the normal rules of the skill. They apply to the full test run:

| Normal | In test mode |
|---|---|
| Run `kit:scripts/project-key.sh` | Run `CONTRIBUTOR_HOME=~/contributor-skill/test kit:scripts/project-key.sh`. Thus `<notes>` is in the sandbox. |
| Global defaults in `~/contributor-skill/defaults/` | Read the real defaults, but write to `~/contributor-skill/test/defaults/`. |
| Write a new catalog or facet in `kit:catalog/<name>/` | Write it in `~/contributor-skill/test/catalog/<name>/`, and run the scripts on that folder. Tell the user the path, so that the user can copy it into the skill. |
| "Location: worktree": worktree `<root>-contrib-<slug>` on the feature branch of the plan | Worktree `~/contributor-skill/test/worktrees/<slug>` on the branch `contrib-test/<slug>`. |
| "Location: checkout": the user makes the feature branch in the checkout | No change. The user makes the branch and runs the clean-up commands of Close. |
| "Artifacts: project" | Write the artifacts into the sandbox only. Do not copy them into the feature branch. |
| Notes sync (`kit:workflow/notes-sync.md`) | The sandbox is in the notes home, so the sync works as normal. The save points also commit the sandbox. Thus a test run can continue on a different machine. |

**Never do these actions in test mode:**
- push the project, open or change a pull request, or comment on one (a push of the notes repo is permitted, as `sync.md` says)
- create, change, or close an issue (you can read the tracker)
- change the main checkout of the user, or its branches
- write outside the sandbox, except the test worktree and the test branches.

When the normal flow comes to one of these actions, do not do it. Show what you would do (for example the issue text or the PR description), and continue.

The user can permit one of these actions for one test run. Record the permission in `decisions.md` and in `REPORT.md`, with its exact scope (for example "change the status of the issues of <person>"). Do the action only inside that scope. Do not widen a permission by yourself: for a new issue, a new branch, or a new action, ask again.

Ask the questions of the flow as normal. The user can give test answers. Do not tell the user that an answer is "wrong" for a real project.

## 3. Watch the skill

You test the skill, not only the project. During the run, record each problem of the skill in `~/contributor-skill/test/REPORT.md`, at the time that it occurs. Record these problems:
- an instruction that is not clear, or that has two possible meanings
- an instruction that conflicts with another instruction
- a missing instruction: you had to make a decision that the skill does not give
- a script error, or a script output that is not correct
- a question to the user that was difficult to answer, or that had too many options
- a step that used much context or time for little value.

For each problem, write: the phase, the `kit:` file and section, what occurred, and a proposed change. Do not change the skill files during the test run.

## 4. End of the test run

1. Stop at the end of the phase. Tell the user in one line that the phase is complete.
2. Show the problems of `REPORT.md` as a short list.
3. If the run made a test worktree or test branches, delete them (`git worktree remove`, `git branch -D contrib-test/<slug>`, and `kit:scripts/wave-clean.sh --force` for step worktrees).
4. Ask the user:
   - **Delete the sandbox**: delete `~/contributor-skill/test/` except `REPORT.md`. Tell the user that the report stays.
   - **Keep the test notes**: keep the sandbox for a later test phase.
   - **Delete everything**: delete `~/contributor-skill/test/`, also the report.
