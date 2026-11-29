# Propose

Back to `kit:SKILL.md`, section 5.

You propose work, as a peer who knows the project. The user selects the work.

## 1. Find candidates

Look in these sources. Stop when you have 6 good candidates.
1. **Open issues** in the tracker of `tools.md`. Use the connector, or `gh issue list` for GitHub. Prefer issues with no assignee, or issues assigned to the user.
2. **`<notes>/issues.md`**, if the project has no tracker.
3. **Goals of the user** in `decisions.md` and `vision.md`.
4. **Gaps that you found:** the "Not clear:" items of the notes, missing tests, `TODO` and `FIXME` comments (`rg -n 'TODO|FIXME'`), and inconsistent style.
5. **Plans with the status `planning`** in `<notes>/plans/`.

## 2. Select 2 to 4

Select the 2 to 4 candidates with the best value for the effort. Prefer a mix: one small task, and one larger task. Do not propose a task that needs a feature that the language files do not approve, unless you say so.

## 3. Ask the user

Use AskUserQuestion with one question and one option for each candidate:
- **Label:** a short title.
- **Description:** the source (issue key, file, or note), the size (small, medium, large), and one sentence about the value.

The user can also type a different task in "Other".

## 4. Start the plan

Go to `kit:workflow/04-plan.md` with the selected task.
