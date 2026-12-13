# Propose

Back to `kit:SKILL.md`, section 5.

You propose work, as a peer who knows the project. The user selects the work.

## 1. Find candidates

Look in these sources. Stop when you have 6 good candidates.
1. **Open issues** in the tracker of `tools.md`. Use the connector, or `gh issue list` for GitHub. Prefer issues with no assignee, or issues assigned to the user.
2. **Local issues on the status page** (`<notes>/status.html`, column To Do), if the project has no tracker.
3. **Goals of the user** in `decisions.md` and `vision.md`.
4. **Gaps that you found:** the "Not clear:" items of the notes, missing tests, `TODO` and `FIXME` comments (`rg -n 'TODO|FIXME'`), and inconsistent style.
5. **Plans with the status `planning`** in `<notes>/plans/`.
6. **A conformity pass** (`kit:workflow/conformity.md`), when the catalogs of the project have rule facets. Propose it if `<notes>/conformity.md` has no report, or if a catalog of the project changed after the last report (`git log` of `kit:catalog/<name>/`). The user can also type "conformity pass" in "Other".
7. **Correction tasks of a conformity report:** the items with the status `proposed` that a conformity plan added to its section "New issues".

Also look at the **branches of other people**. They are not candidates, but they can touch a candidate:
1. Run `git fetch --prune`.
2. List the remote branches with commits that are not in the base branch: `git branch -r --no-merged origin/<base branch>`.
3. For each branch, get the author, the date of the last commit, and the changed files (`git diff --stat origin/<base branch>...<branch>`). Get the pull request, if there is one (`gh pr list --head <branch>`, or the connector of the git host).

## 2. Select 2 to 4

Select the 2 to 4 candidates with the best value for the effort. Prefer a mix: one small task, and one larger task. Do not propose a task that needs a feature that the language files do not approve, unless you say so.

If a branch of another person changes the files or the issue of a candidate, say so in the description of that candidate.

## 3. Ask the user

Use AskUserQuestion with one question and one option for each candidate:
- **Label:** a short title.
- **Description:** the source (issue key, file, or note), the size (small, medium, large), and one sentence about the value.

The user can also type a different task in "Other".

## 4. Start the plan

Go to `kit:workflow/04-plan.md` with the selected task.
