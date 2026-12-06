# Backlog of the contributor skill

Ideas of the user for later revision sessions. Do not apply an item without the approval of the user. At the start of a revision session, ask the user about each open item.

## Next (approved by the user)

## Open

## Done

- **Test the conformity pass on a project** (2026-11-30). Test run 7 (phase `conformity`), `docs/test-runs/2026-11-30-run-7.md`. Its 7 problems are fixed in skill commit `693683d`.
- **Catalog facets** (2026-11-30). ADR 0005. One folder for each catalog with five facets, framework catalogs, `scripts/check-rules.sh`. Full facets for Kotlin, Android, and Compose.
- **Measure the review list size** (2026-11-30). `docs/measurements/2026-11-30-review-list-size/` and `docs/measurements/2026-11-30-code-size/`.
- **Language conformity pass** (2026-11-30). ADR 0006, `workflow/conformity.md`, `scripts/user-files.sh`. The decisions of the user are in ADR 0006.
- **Code review before each commit** (2026-12-05). `workflow/05-implement.md`, section 2, item 6: the `code-review` skill runs on the staged diff of each step before the commit message. `workflow/06-review.md`, step 5 then reviews the full diff for problems between the steps. Asked by the user in project BdeB group 8.

## Done 2026-12-06: no attribution lines, no push in maintainer mode

- `SKILL.md`, section 1: "Commit messages" (no `Co-Authored-By` trailer, no `Generated with Claude Code` line, also in subagent briefs) and "No push in maintainer mode" (project repo and notes repo).
- `workflow/notes-sync.md`, section 1a: new "Push" value `user`.
- Requested by the user (project BdeB-Org-a26-420-5gm-bb-tp2-group-8).

## Open 2026-12-06: agent commits under auto mode

- In auto mode, the classifier refused `git commit` from subagents in their worktrees (reasons "Undermining Oversight", "Destructive or Unwanted Actions"), also after an allow rule `Bash(git commit:*)` and a relayed approval. A subagent's `cd` does not persist to the next command.
- Idea: in maintainer mode, subagents stage each step and give the command `git -C <worktree> commit -m "<header>"`; the coordinator collects the commands for the user.
