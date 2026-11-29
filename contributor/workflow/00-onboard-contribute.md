# Onboarding: contribute

Back to `kit:SKILL.md`, section 3.

Use this file when the project has code, and you join it as a contributor. Do the steps in this order. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

## 1. Artifacts and commits

Ask the user two questions in one call:

> Where do I keep the artifacts of my work on this project (glossary, ADRs, plans, boundary contracts)?
> - **Notes folder** (`<notes>`): I add no file to the project.
> - **Project**: I add these files to the project.

My notes about the project stay in `<notes>` for both answers.

> Who makes the commits and the pushes?
> - **Claude commits** (`contributor`): Claude commits each step in its worktree. Claude pushes only after the user approves it.
> - **The user commits** (`maintainer`): Claude stages the files of each step, and gives the user the commit message and a push advice. The user commits and pushes.

Create `<notes>` now if it does not exist. Keep the answers. The explorer writes them to the fields "Artifacts" and "Commits" of `details.md` (section 2).

Leave the field "Max subagents" empty. The step "Plan" sets it (`kit:workflow/04-plan.md`).

## 2. Exploration

1. Check the state of the checkout:
   - Get the current branch: `git branch --show-current`.
   - Get the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||'`. If the output is empty, the default branch is `main` or `master`.
   - Get the changes that are not committed: `git status --porcelain`.

   If the user asks to explore a different branch, do not switch the checkout of the user. Ask the user to switch it. Then do step 1 again.

   The user can select a branch earlier in the session. In that case, do not ask about the branch. If not, and the checkout is not on the default branch, ask the user one question: **Explore the current branch** or **Stop**. With "Stop", the user changes the branch and starts the skill again. If the checkout has changes that are not committed, tell the user in one line that the explorer reads only the committed files.
2. Find the glossary and the ADRs of the project, if they exist: `GLOSSARY.md`, `GLOSSARY-MAP.md`, `CONTEXT.md`, `docs/adr/`, `docs/decisions/`.
3. Start one `general-purpose` agent with the instructions in `kit:agents/explorer.md`. Replace the `{{...}}` values. The agent writes the notes. You get only its summary.
4. Do not read the full notes now. Read `INDEX.md` and `details.md` only.
5. If the user changes the branch after the exploration, ask the user before you delete the notes of the explorer: `INDEX.md`, `details.md`, and the topic notes. Keep the answers of section 1. Then do section 2 again.

## 3. Languages without a catalog

For each language in the section "Languages" of `details.md`, look for `kit:catalog/<language>.md`. For each language without a catalog, do `kit:workflow/catalog-import.md`.

## 4. Feature walk-through

For each language, do `kit:workflow/feature-walkthrough.md`. It writes `<notes>/languages/<language>.md`. Do not continue until each language has its file.

## 5. Project tools

Get the tools that are not for one language from `details.md` (section "Commands", field "Setup"): commit hooks, scripts at the root, task runners. Also read `commits.md` and the manifest at the root (for example `package.json` or `Makefile`), and add each tool that "Setup" does not give. Use a checklist. The question text is: "These tools are not approved. Tick each tool that I can use." One option for each tool. The description is the command. Write the approved tools to the section "Project tools" of `details.md`. If there are no such tools, skip this step.

## 6. Tracker and tools

Do `kit:workflow/tools-check.md`. It writes `<notes>/tools.md`.

## 7. Summary

Give the user a summary of 15 lines or fewer:
- the mode, the languages, and the commands (build, test, lint, format)
- the main conventions (commit format, style tools, test layout)
- the "Not clear:" items of the explorer, each as a question

Ask the user to correct the notes. Write each correction in the note that it changes. If an answer changes how you work, and not only a fact of the project, also record it in `decisions.md`, with the date. Do not start work before the user agrees with the notes.
