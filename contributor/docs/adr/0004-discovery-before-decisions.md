# Discovery before decisions in the setup

In contribute mode, the setup first learns the project with no questions (the discovery), and asks the user only after that. The order of the setup is:

1. Start: the dependency check, one question about a notes repo (one time for each machine), and the mode question (co-create or contribute).
2. Discovery, with no questions:
   - the branches: the current branch, and `main`, `master`, and `dev`
   - the explorer
   - a catalog for each language without one, written without a question
   - the feature detection and the tool scan
3. Decisions:
   - the knowledge level, then the external sources (a separate add-on to the knowledge level)
   - the candidate features and the tools
   - the summary
   - last, the permissions for the artifacts, the commits, and the push of the notes

The user selected this order on 2026-11-30, after the review of test run 5. Before, the setup asked up to 6 questions (notes sync, push permission, mode approval, artifacts, commits, branch) before it looked at the project.

## Considered Options

- Keep the old order: the first questions came before the skill showed any value. Some of them (push permission, artifacts) did not matter until much later.
- Ask everything at the end, also the mode: the discovery of a co-create project is different (no code), so the mode must come first.
- Ask the catalog import: a catalog is a general source about the language. Thus the skill writes it without a question, and the summary tells the user.

## Consequences

- Permissions must be in place before the start. The README lists the dependencies and the permissions, each with its reason. `scripts/check-deps.sh` runs at the start of each session.
- The approved features are an information line, not a checklist. The user refuses a feature in the summary.
- The design sync question moved out of the setup. Implement asks it at the first visual change.
- The notes home can start local. The remote and the push permission come at the end of the setup, or at the first handoff.
- "Checked at commit" is the last common commit of the current branch and the default branch. Thus the drift check can compare the notes with the default branch.
- The co-create onboarding keeps its old order for now. It will change in a later revision.
