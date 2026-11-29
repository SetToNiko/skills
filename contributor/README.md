# contributor

A Claude Code skill. The agent acts as a peer developer on your project. You are the maintainer. The agent learns the project and records its conventions in notes. It proposes work and plans the work together with you. It does the work in its own worktree and gives the work to you for review. It can also build a new project together with you.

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
3. Recommended skills: `asd-ste100` (required for all writing), `grill-with-docs` (for planning, with `grilling` as the fallback), `domain-modeling`.

## Where the files go

| Files | Folder |
|---|---|
| Notes of a project | `~/.claude/contributor/projects/<owner>-<repo>/` |
| Global defaults of each language (a template for new projects) | `~/.claude/contributor/defaults/` |
| Catalogs of language features | `catalog/` in this folder |

The skill adds no file to your project unless you agree.

## Status

Version 0.1.0. The first version has all parts of the design. Onboarding: contribute and co-create, the drift check, and the tracker and tools check. Language features: the walk-through, 7 catalogs (Rust, Kotlin, TypeScript, JavaScript, HTML, CSS, Python), and the catalog import. Work loop: propose, plan with the architecture pass, implement in single or parallel mode, review, and close. One test run (setup phase, 2026-11-29) is recorded in [docs/test-runs/](docs/test-runs/).

**Test mode.** During the development of the skill, use `/contributor test [<phase>]`. It runs one phase (for example `setup`, `plan`, or `implement`) in the sandbox `~/.claude/contributor-test/`, publishes nothing, and writes the problems of the skill to `REPORT.md` in the sandbox. See [workflow/test-mode.md](workflow/test-mode.md).

The scripts need `git`, `bash`, and `rg` (ripgrep). The STE linter of `asd-ste100` needs `python3`.

The design is in [DESIGN-INTERVIEW.md](DESIGN-INTERVIEW.md), [GLOSSARY.md](GLOSSARY.md), and [docs/adr/](docs/adr/).
