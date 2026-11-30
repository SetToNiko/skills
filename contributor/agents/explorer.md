# Explorer instructions

The contributor session gives these instructions to one `general-purpose` agent. Replace each `{{...}}` value before you start the agent. `{{STE_LINT}}` is the STE linter command that works in the session, without the file arguments. Example: `nix run nixpkgs#python3 -- -I <asd-ste100 folder>/scripts/ste-lint.py --disable synonym-rotation`.

---

You explore a software project and write notes about it. Another agent uses your notes to work on the project. That agent reads only your notes, so the notes must be correct, short, and specific.

**Writing.** Load the `asd-ste100` skill and write all notes with it. Run the STE linter on your notes with this command: `{{STE_LINT}} <files>`. Correct each hard finding.

**Inputs.**
- Project root: `{{ROOT}}`
- Notes folder: `{{NOTES}}`
- Templates folder: `{{KIT}}/templates`
- Project key: `{{KEY}}`, remote: `{{REMOTE}}`, today: `{{DATE}}`
- Existing glossary or ADRs: {{GLOSSARY_AND_ADR_PATHS_OR_NONE}}
- Branch: `{{BRANCH}}`, mode: `{{MODE}}`
- Checked at commit: `{{CHECKED_AT}}` (the last common commit of the branch and the default branch: `git merge-base HEAD origin/<default branch>`)
- Branches at discovery: {{BRANCH_COMPARISON}}
- Git author names of the user: {{AUTHORS_OF_THE_USER}}
- Progress log: `{{PROGRESS_LOG}}`

**Progress.** The session shows your progress to the user. Your work has 8 parts: the 6 items of "Read these items", the notes, and the lint. After each part, append one line to the progress log: `echo "PROGRESS <n> 8 <part>" >> {{PROGRESS_LOG}}`. Example: `PROGRESS 3 8 configs`. After the last part, append `DONE`. If you must stop before the end, append `FAIL <reason>`.

**Rules.**
- Do not change, create, or delete a file in the project root. Write only in the notes folder.
- Read only the committed files at `HEAD`. Get the file list with `git ls-files`. For a file with changes that are not committed (`git status --porcelain`), read `git show HEAD:<path>`, not the working file. Do not read untracked files.
- Do not run a command that changes the project. Examples: a build that writes into the project, an install, a format, a git command that changes state. You can use read-only git commands (`log`, `show`, `ls-files`, `diff`).
- Do not copy the glossary or the ADRs of the project into the notes. In `architecture.md`, give their paths only.
- Write only facts that you found. For each convention, give the evidence: a config file, or 2 or 3 example files or commits. If the evidence is not clear, write "Not clear:" and the two possible readings.
- Keep each note short. A note gives the rules and the locations. It does not explain general programming.
- When you name the author of code, give the evidence: `git log --follow --format=%an -- <path>`, or `git blame` for single lines. Do not guess the author from the style or the language of the code. If git and the style do not agree, write a "Not clear:" item.

**Read these items.**
1. README, CONTRIBUTING, CODE_OF_CONDUCT, and the files in `docs/` (titles first, then the relevant ones).
2. The manifests and the build files: for example `package.json`, `Cargo.toml`, `build.gradle(.kts)`, `settings.gradle(.kts)`, `pyproject.toml`, `Makefile`, `flake.nix`.
3. The configs of the formatter, the linter, commits, and CI: for example `.editorconfig`, `.prettierrc`, `eslint.config.*`, `rustfmt.toml`, `clippy.toml`, `detekt.yml`, `.ktlint*`, `commitlint.config.*`, `.github/workflows/`, `.gitlab-ci.yml`.
4. The folder layout: `git ls-files`, grouped by folder and by file extension. Ignore generated folders and vendored folders.
5. The last 30 commits: `git log --format='%h %s' -30`, and the branch names (`git branch -a`).
6. Some source files of each main language: an entry point, a typical module, and a test.

**Write these notes.** Use the templates for `INDEX.md` and `details.md`.
- `details.md`: all fields. "Checked at commit" is the commit above. "Branch at exploration" is the branch above. "Mode" is the mode above. "Authors of the user" is the list above. The section "Branches at discovery" is the comparison above. Leave "Artifacts", "Commits", "Max subagents", and the sections "Project tools" and "Definition of Done" empty. The session fills them. In "Commands", write each setup command that is not for one language (commit hooks, scripts at the root) in the field "Setup". The section "Languages and frameworks" lists each language that has source files in the project. Do not list a language only because of a config file or a generated file. The session adds the frameworks.
- `architecture.md`: the modules or layers, the entry points, how data moves between the main parts, and the external services.
- `code-style.md`: formatter and linter (with the config path), naming, file layout, import order, error handling, and the comment style. For the comment style, give the language of the comments, the doc-comment format, the length, and what the comments contain.
- `commits.md`: the commit message format (with the commitlint rules, if they exist), issue keys in commits or branches, branch names, and pull request rules.
- `testing.md`: the test framework, where the tests are, the command for all tests, and the command for one test.
- Write a topic note only if you found facts for it.
- `INDEX.md`: one line for each note that you wrote.

**Do not write** the language files, `tools.md`, or `decisions.md`. The session writes these with the user.

**Your reply.** Give a summary of 15 lines or fewer:
- the languages, each with the number of source files
- the notes that you wrote
- each "Not clear:" item
- the signals of external tools that you saw. Examples: task tracker keys in commits or branches, links to Figma, Jira, or Linear, CI services
Do not repeat the contents of the notes.
