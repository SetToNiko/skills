# contributor

A Claude Code skill. The agent acts as a peer developer on your project. You are the maintainer. The agent learns the project and records its conventions in notes. It proposes work and plans the work together with you. It does the work in its own worktree or in your checkout, and gives the work to you for review. It can also build a new project together with you.

Start it with `/contributor`. The skill never starts by itself.

## Install

1. Link the skill folder:
   ```sh
   ln -s ~/skills/contributor ~/.claude/skills/contributor
   ```
2. Add this line to `~/.claude/CLAUDE.md`. The skill is hidden from the model. Without this line, the agent cannot recommend the skill:
   ```md
   - When the user starts feature work in a repository, recommend that they type `/contributor`. Do not start it yourself.
   ```
3. Install the dependencies and allow the permissions of the next two sections. The skill checks the dependencies at the start of each session (`scripts/check-deps.sh`). If a required one is missing, it stops until you install it.

## Dependencies

**Required.** The skill stops without them.

| Dependency | Why |
|---|---|
| `git` | Reads the project history, compares the branches, and keeps the notes repo. |
| `bash`, `awk`, `sed`, `realpath` | Run the scripts of the skill. |
| `rg` (ripgrep) | Searches the project for language features and `TODO` comments. |
| `python3` (or `nix`) | Runs the STE linter of `asd-ste100`. |
| Skill `asd-ste100` | All text of the skill (notes, plans, commits, chat) uses Simplified Technical English. |

**Optional.** The skill tells you when one is missing, and continues without the function.

| Dependency | Why |
|---|---|
| `pdfinfo`, `pdftotext`, `pdftoppm`, `tesseract` (or `nix`) | Read a PDF source of what the contributor knows, also the code in the images of slides. `pdfinfo` gives the page count for the progress bar. |
| `gh` (GitHub) or `glab` (GitLab) | Read and open pull requests and issues. Without it, you open the pull requests. |
| Skills `grill-with-docs` (or `grilling`), `domain-modeling` | Planning interview, glossary, and ADRs. |
| **An issue tracker with an MCP connector (strongly recommended)** | The skill reads the issues and the Definition of Done, proposes work from the issues, and updates the issue status. Without it, these steps depend on you. |

## Permissions

Allow these in Claude Code, so that the discovery of a new project runs without a prompt:

| Permission | Why |
|---|---|
| Bash: read-only `git` commands, and `git fetch` | Discovery reads the history and compares the current branch with `main`, `master`, and `dev`. |
| Bash: `git` in `~/contributor-skill/` (commit, pull, and push) | Saves and syncs the notes. Push only as you allow at the end of the setup. |
| Bash: the scripts in `scripts/`, `rg`, and `git blame` | Feature detection, boundary check, dependency check, source map, progress bars, and the files of the user for a conformity pass. |
| Read and write in `~/contributor-skill/` and in `catalog/` of this folder | The notes, and a new catalog for a language without one. |
| WebSearch and WebFetch | Write a catalog from the official reference of the language. |
| Agent (subagents) | The explorer of the discovery, and the implementers of parallel mode. |
| Monitor | Shows a progress bar for each task that can take more than 5 seconds. Progress logs go in `${TMPDIR:-/tmp}/contributor-progress/`. |
| The MCP tools of your tracker and design tool | Read issues, change their status as you allow, and update the design. |

The skill runs the build and test commands of your project only after you approve them in the setup. It writes into your project only in the work folder of a plan.

## Where the files go

| Files | Folder |
|---|---|
| Notes of a project | `~/contributor-skill/projects/<owner>-<repo>/` |
| Global defaults of each language (a template for new projects) | `~/contributor-skill/defaults/` |
| Catalogs of languages and frameworks (features, style, organization, tools, practices) | `catalog/<name>/` in this folder. Format: `catalog/FORMAT.md` |
| Sync settings (remote, push permission) | `~/contributor-skill/sync.md` |
| Test sandbox | `~/contributor-skill/test/` |

The skill adds no file to your project unless you agree.

**First run.** The skill asks if you have a notes repo. Then it asks if you contribute to the project or co-create it. In contribute mode, it explores the project first, with no questions. Then it asks about the knowledge of the contributor, the sources, the tools, and the summary. The permissions for artifacts, commits, and pushes come last.

**Many machines.** `~/contributor-skill/` is a git repo. At the end of the first setup, the skill asks for the URL of a private repo, and asks if it can push without asking. Then it pulls the notes at the start of each session and commits them at the end of each step. To move a session, tell the skill "handoff". On the other machine, run `git clone <url> ~/contributor-skill` one time, then start `/contributor` in the project. Details: `workflow/notes-sync.md` and `docs/adr/0003-notes-home-synced-with-git.md`.

## Status

Version 0.1.0. The first version has all parts of the design. Onboarding: contribute and co-create, the drift check, and the tracker and tools check. Language features: the walk-through and the catalog import. Catalogs with five facets (features, style, organization, tools, practices): Kotlin, and the frameworks Android and Compose. Features only: Rust, TypeScript, JavaScript, HTML, CSS, Python. A code review runs the `violation` rules of the catalogs with `scripts/check-rules.sh`. A conformity pass checks all code of the user against the catalogs, and gives a report (`workflow/conformity.md`). Work loop: propose, plan with the architecture pass, implement in single or parallel mode, review, and close. One test run (setup phase, 2026-11-29) is recorded in [docs/test-runs/](docs/test-runs/).

**Test mode.** During the development of the skill, use `/contributor test [<phase>]`. It runs one phase (for example `setup`, `plan`, or `implement`) in the sandbox `~/contributor-skill/test/`, publishes nothing, and writes the problems of the skill to `REPORT.md` in the sandbox. See [workflow/test-mode.md](workflow/test-mode.md).

The design is in [DESIGN-INTERVIEW.md](DESIGN-INTERVIEW.md), [GLOSSARY.md](GLOSSARY.md), and [docs/adr/](docs/adr/).
