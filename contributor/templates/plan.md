# Plan {{NNN}}: {{TITLE}}

- **Status:** planning | active | review | done
- **Kind:** change | conformity
- **Slug:** `{{slug}}`
- **Issue:** {{TRACKER_LINK_OR_NONE}}
- **Contract:** `{{CONTRACT_PATH}}`
- **Mode:** single | parallel
- **Max subagents:** {{N_OR_EMPTY}}
- **Base branch:** `{{BASE_BRANCH}}`
- **Base commit:** `{{BASE_COMMIT}}`
- **Feature branch:** `{{FEATURE_BRANCH}}`
- **Location:** worktree | checkout
- **Worktree:** `{{WORKTREE_PATH}}`
- **Pull request:** {{LINK_OR_NONE}}

<!-- The scripts read the header values. Write only the value in backticks: an absolute path, a branch name, or a commit. Put notes in the log, not after the value.
"Base branch" is always a branch name: the branch that gets the merge (for example `main`).
"Base commit" is the commit where the plan starts. Implement writes it (`kit:workflow/05-implement.md`, section 1). -->

## Goal

<!-- 1 to 3 sentences: what changes for the user of the project, and why. -->

## Out of scope

<!-- What this plan does not do. The new issues for that work. -->

## Steps

<!--
One line for each step. One step is one commit. The scripts read this format:
- [ ] S1 <Title>: <what the step does> | Wave: 1 | Depends: none | Owns: <path>, <path> | Check: <how to check the step>
Rules:
- The ids are S1, S2, S3, ... in order.
- Owns: the files and folders that the step can change. A folder ends with "/". Each path must be in the "Owns" section of the contract.
- Depends: the steps that must be done first, or "none".
- Wave: in single mode, each step has its own wave (1, 2, 3, ...). In parallel mode, steps in the same wave own no common file.
- Check: a command or an observable result.
-->

## New issues

<!-- The issues that the planning or the review found. For each: title, tracker link (or "local"), and status (proposed, created, kept local, rejected). Close asks the user about each "proposed" item. -->

## Review

<!-- Each review comment and its result: fixed (commit), or declined (reason and the decision of the user). -->

## Log

<!-- One line for each event: date, event. Examples: plan approved, step S2 done, boundary crossing approved, pull request opened, merged. -->
