# Onboarding: contribute

Back to `kit:SKILL.md`, section 3.

Use this file when the user selected the mode "contribute". Do the steps in this order. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

The onboarding has two parts:
- **Part 1, discovery (sections 1 to 5):** you learn the project. Do not ask the user a question in this part. If a step needs a decision of the user, write it as a "Not clear:" item. The summary (section 10) asks it.
- **Part 2, decisions (sections 6 to 11):** the user decides the knowledge of the contributor, the tools, and the permissions. The permissions for the artifacts, the commits, and the push come last.

Create `<notes>` now if it does not exist.

# Part 1: Discovery

## 1. Branches

1. Get the state of the checkout:
   - the current branch: `git branch --show-current`
   - the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||'`. If the output is empty, the default branch is `main` or `master`.
   - the changes that are not committed: `git status --porcelain`
2. Run `git fetch --prune`. It changes only the remote branches of the local repository, not the checkout.
3. Find the important branches: the default branch, `main`, `master`, and `dev`. Use the remote branch (`origin/<name>`) if it exists, or else the local branch. Skip the current branch and the branches that do not exist.
4. For each important branch, get:
   - the commits that the current branch has and the branch does not have, and the reverse: `git rev-list --left-right --count HEAD...<branch>`
   - the date of its last commit: `git log -1 --format=%cs <branch>`
   - the folders where the two branches differ: `git diff --dirstat=files,10 <branch>...HEAD`
5. Find the other remote branches with commits that are not in the default branch: `git branch -r --no-merged origin/<default branch>`. For each one, get the author and the date of its last commit (`git log -1 --format='%an %cs' <branch>`). These are often the work of teammates.
6. Write the results of steps 4 and 5 into `details.md`, section "Branches at discovery".

Discovery always uses the current branch. Do not switch the checkout. If the checkout has changes that are not committed, the explorer reads only the committed files. The summary tells the user.

## 2. Exploration

1. Find the glossary and the ADRs of the project, if they exist: `GLOSSARY.md`, `GLOSSARY-MAP.md`, `CONTEXT.md`, `docs/adr/`, `docs/decisions/`.
2. Find the git author names of the user. Read `git config user.name` and `git config user.email`. Then compare them with each author of `git log --format='%an <%ae>'`:
   - The name or the email is the same: the author is the user.
   - The author name contains the user name, or the email is a GitHub noreply address (`<id>+<login>@users.noreply.github.com`): give it to the explorer as "Not clear". A merge on GitHub often has such an author. The summary asks the user.
3. Start one `general-purpose` agent with the instructions in `kit:agents/explorer.md`, in the background. Replace the `{{...}}` values. The agent writes the notes. You get only its summary. Show its progress with its progress log (`kit:SKILL.md`, section 1, "Progress").
4. Do sections 3 to 5 while the explorer runs. They do not need its notes. Do not write `INDEX.md` or `details.md` while the explorer runs. Keep your results, and write them after the explorer is done.
5. When the explorer is done, read `INDEX.md` and `details.md` only. Do not read the full notes now. Then write the results of sections 3 to 5 into the notes, and add their files to `INDEX.md`.

## 3. Catalogs

Do `kit:workflow/catalog-import.md`. It finds the catalogs of the languages and the frameworks of the project (section 1). It writes the missing catalogs and facets (sections 2 and 3), and compares the versions (section 4). Do not wait for the section "Languages" of the explorer. After the explorer is done, write the catalogs of the project into `details.md`, section "Languages and frameworks".

## 4. Feature detection

For each catalog of the project (languages and frameworks), do section 1 of `kit:workflow/feature-walkthrough.md` (the detection). Keep the output for section 8.

## 5. Tool scan

Do sections 1 and 2 of `kit:workflow/tools-check.md` (the signals and the connected tools). They ask no question.

# Part 2: Decisions

Do sections 6 to 9 for one language at a time. A framework catalog goes with its base language (the field "Builds on" of its `INDEX.md`). It uses the same knowledge level and the same source, with no new question. Its candidates join the candidate list of the language.

## 6. Knowledge level

Do section 2 of `kit:workflow/feature-walkthrough.md`: the preset, or the global defaults.

## 7. External sources

Do section 3 of `kit:workflow/feature-walkthrough.md`: ask for a source, then map it.

## 8. Features

Do sections 4 and 5 of `kit:workflow/feature-walkthrough.md`: the default state of each feature, then the candidate list.

## 9. Tools

1. Do sections 6 to 8 of `kit:workflow/feature-walkthrough.md`: the tools of the language, the language file, and the global defaults. Do not continue until each language has its file.
2. **Project tools** (one time, not for each language): these are the commit hooks, the scripts at the root, and the task runners. Get them from `details.md` (section "Commands", field "Setup"). Also read `commits.md` and the manifest at the root (for example `package.json` or `Makefile`), and add each tool that "Setup" does not give. Use a checklist. The question text is: "These tools are not approved. Tick each tool that I can use." One option for each tool. The description is the command. Write the approved tools to the section "Project tools" of `details.md`. If there are no such tools, skip this step.
3. Do section 3 of `kit:workflow/tools-check.md`: the issue status rule and the missing connectors.

## 10. Summary

Give the user a summary of 15 lines or fewer:
- the mode, the languages and the frameworks (with their catalogs), and the commands (build, test, lint, format)
- the branches: the current branch, and the important branches with the counts of section 1
- the main conventions (commit format, style tools, comment style, test layout)
- the authors of the user that discovery found
- each catalog or facet that discovery wrote or updated, with its path in the skill folder. The user can commit it to the skill repo.
- each catalog with a newer major version in the project (`kit:workflow/catalog-import.md`, section 4), as a question
- each gap: an optional tool that is missing, a fallback that discovery used, or a tracker without an MCP connector
- the "Not clear:" items of the explorer and of discovery, each as a question
- each rule of the user in the memory of Claude Code for this project that the notes do not have. Ask: copy it into `decisions.md` or `code-style.md`, or not (`kit:workflow/notes-sync.md`, section 6)

Ask the user to correct the notes. Write each correction in the note that it changes. If the user refuses an approved feature, move it to "Not approved" in the language file with the reason "refused", and update the global defaults. If an answer changes how you work, and not only a fact of the project, also record it in `decisions.md`, with the date.

If the user asks for a discovery on a different branch, do not switch the checkout of the user. Ask the user to switch it. Then ask before you delete the notes of the explorer (`INDEX.md`, `details.md`, and the topic notes), and do sections 1 and 2 again. Keep the answers of sections 6 to 9.

## 11. Artifacts, commits, and push

This is the last step of the onboarding. Ask the user two questions in one call:

> Where do I keep the artifacts of my work on this project (glossary, ADRs, plans, boundary contracts)?
> - **Notes folder** (`<notes>`): I add no file to the project.
> - **Project**: I add these files to the project.

My notes about the project stay in `<notes>` for both answers.

> Who makes the commits and the pushes?
> - **Claude commits** (`contributor`): Claude commits each step in the work folder. Claude pushes only after the user approves it.
> - **The user commits** (`maintainer`): Claude stages the files of each step, and gives the user the commit message and a push advice. The user commits and pushes.

Write the answers into the fields "Artifacts" and "Commits" of `details.md`. Leave the field "Max subagents" empty. The step "Plan" sets it (`kit:workflow/04-plan.md`).

Then do `kit:workflow/notes-sync.md`, section 1a (the remote and the push permission of the notes repo).

Do not start work before the user agrees with the notes.
