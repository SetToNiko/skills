# Notes of {{KEY}}

Read this file first in each session. Then read only the notes that the current step needs.

Session state: {{PHASE}}, {{NEXT_ACTION}}, {{DATE}}

Active on: none

<!-- The machine of the active session: `Active on: <hostname>, <date>`, or `none` after a handoff (`kit:workflow/notes-sync.md`, section 2). -->

Status page: none

<!-- The URL of the status page of this project, or `none`. Its source is `status.html` in this folder (`kit:SKILL.md`, section 1, "Status page"). -->

QA page: none

<!-- The URL of the QA page of this project, or `none`. Its source is `qa.html` in this folder (`kit:SKILL.md`, section 1, "QA page"). -->

| File | Contents | Read it when |
|---|---|---|
| `details.md` | Root, remote, mode, languages, commands, artifact location, drift-check commit | Always |
| `tools.md` | Task tracker, connectors, other tools | You create or change an issue, or you use an external tool |
| `languages/<language>.md` | Tools and approved features of one language | You write code in that language |
<!--
Add one line for each topic note when you create it. Examples:

| `architecture.md` | Modules, layers, data flow | You plan or change structure |
| `code-style.md` | Formatter, linter, naming, file layout | You write code |
| `commits.md` | Commit, branch, and pull request conventions | You commit, push, or open a pull request |
| `testing.md` | Test framework, test layout, how to run one test | You write or run tests |
| `decisions.md` | Decisions of the maintainer | You plan, or you disagree with an approach |
| `conformity.md` | Accepted deviations from the catalogs, and the conformity reports | You run a conformity pass, or you review code |
| `status.html` | Status page: kanban board and checklist (main source of local issues if the project has no tracker) | You start, save, or hand off a session; you create or read a local issue |
| `qa.html` | QA page: QA items of each step, tested before its commit (data in the artifact database) | You stage a step, read QA results, or check a gate |
-->
