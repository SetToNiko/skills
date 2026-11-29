# Onboarding: contribute

Back to `kit:SKILL.md`, section 3.

Use this file when the project has code, and you join it as a contributor. Do the steps in this order. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

## 1. Artifact location

Ask the user one question:

> Where do I keep the artifacts of my work on this project (glossary, ADRs, plans, boundary contracts)?
> - **Notes folder** (`<notes>`): I add no file to the project.
> - **Project**: I add these files to the project.

My notes about the project stay in `<notes>` for both answers.

Record the answer in the field "Artifacts" of `details.md`. Create `<notes>` now if it does not exist.

Leave the field "Max subagents" empty. The step "Plan" sets it (`kit:workflow/04-plan.md`).

## 2. Exploration

1. Check the state of the checkout:
   - Get the current branch: `git branch --show-current`.
   - Get the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD`. If this command fails, the default branch is `main` or `master`.
   - Get the changes that are not committed: `git status --porcelain`.

   If the checkout is not on the default branch, ask the user one question: **Explore the current branch** or **Stop**. With "Stop", the user changes the branch and starts the skill again. If the checkout has changes that are not committed, tell the user in one line that the explorer reads only the committed files.
2. Find the glossary and the ADRs of the project, if they exist: `GLOSSARY.md`, `GLOSSARY-MAP.md`, `CONTEXT.md`, `docs/adr/`, `docs/decisions/`.
3. Start one `general-purpose` agent with the instructions in `kit:agents/explorer.md`. Replace the `{{...}}` values. The agent writes the notes. You get only its summary.
4. Do not read the full notes now. Read `INDEX.md` and `details.md` only.

## 3. Languages without a catalog

For each language in the section "Languages" of `details.md`, look for `kit:catalog/<language>.md`. For each language without a catalog, do `kit:workflow/catalog-import.md`.

## 4. Feature walk-through

For each language, do `kit:workflow/feature-walkthrough.md`. It writes `<notes>/languages/<language>.md`. Do not continue until each language has its file.

## 5. Tracker and tools

Do `kit:workflow/tools-check.md`. It writes `<notes>/tools.md`.

## 6. Summary

Give the user a summary of 15 lines or fewer:
- the mode, the languages, and the commands (build, test, lint, format)
- the main conventions (commit format, style tools, test layout)
- the "Not clear:" items of the explorer, each as a question

Ask the user to correct the notes. Write each correction in the note that it changes. Do not start work before the user agrees with the notes.
