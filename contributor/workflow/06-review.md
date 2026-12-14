# Review

Back to `kit:SKILL.md`, section 5.

You review your own work first. Then the user reviews it.

## 1. Self-review

Do these checks in the work folder. Correct each problem with a new commit, in the format of `commits.md`.
1. **Tests, lint, and format:** run the commands of `details.md`. All must pass.
2. **Boundaries:** `kit:scripts/boundary-check.sh --plan <plan>` must give "OK".
3. **Language features:** for each catalog of the project (`details.md`, section "Languages and frameworks"), find the features that you used:
   `kit:scripts/detect-features.sh kit:catalog/<name> <work folder> <base commit>`.
   Each detected feature must be approved in the language file. If a feature is not approved, change the code, or ask the user (`kit:workflow/feature-walkthrough.md`, section "Later").
4. **Catalog rules:** for each catalog of the project, run `kit:scripts/check-rules.sh kit:catalog/<name> <work folder> <base commit>`. It gives the lines of your diff that break a `violation` rule. Correct each hit in your code. If a project note says something else (for example `code-style.md`), the project note wins. Record the hit in the plan log with the reason. Skip the rules of `<notes>/conformity.md`, section "Accepted".
5. **Code review:** each step had its own review before its commit (`kit:workflow/05-implement.md`, section 2, item 6). Here, run the `code-review` skill on the full diff from the base commit, for problems between the steps. Give it the `review` rules of `style.md` and `practices.md` of each catalog of the project, without the rules of `<notes>/conformity.md`, section "Accepted". Also give it the project notes `code-style.md` and `decisions.md`. Tell it the order: the project notes win over a framework catalog, and a framework catalog wins over a language catalog. A finding names the rule, for example `kotlin/val-default`. Correct each finding, or record in the plan log why it is not a problem. Wait for the report of the review. Do not tell the user that the work can merge while the review runs. If a finding needs work outside the plan, add it to the plan section "New issues" with the status `proposed`. Close asks the user about it.
6. **Acceptance criteria:** check each criterion of the contract. Record the evidence in the plan log.
7. **Writing:** run the STE linter on your text for this plan. That is the plan, the contract, and the PR description of section 2.
   `nix-shell -p python3 --run "python3 -I <asd-ste100 folder>/scripts/ste-lint.py <files>"` (if the system has `python3`, run `python3 -I` directly). Correct each finding.
8. **Definition of Done:** check each rule of `details.md`, section "Definition of Done". Record the evidence in the plan log. A rule that only the user can do (for example a test on a device) goes to the hand-off as a task for the user.
9. **QA gate:** all QA items of the stories of the plan are approved on the QA page (`kit:SKILL.md`, section 1, "QA page"). If not, do not hand off. Tell the user the items that wait.

## 2. Hand off

1. If the field "Artifacts" in `details.md` is `project`: copy the plan, the contract, and the glossary and ADR changes of this plan into the work folder. Put the plan and the contract in `docs/contributor/`. Put the glossary and the ADRs where the `domain-modeling` skill puts them. Make one commit, in the format of `commits.md`.
2. Write the PR description from the plan, with STE text. Give the goal, a summary of the steps, the contract (Owns and frozen interfaces), the acceptance criteria with their evidence, and the crossings. End it with the attribution lines that the session gives for pull requests, if it gives them.
3. Tell the user that the work is ready. Give the feature branch, the number of commits, and the result of the self-review in 5 lines or fewer. Ask:
   - **Push and open a PR** (or an MR): push the feature branch, and open the pull request with the description.
   - **Review it locally first**: the user reads the branch or the worktree.
   - **Push only**

Do not push before the user selects an option that pushes.

If the field "Commits" in `details.md` is `maintainer`, do not ask the question of step 3. Give the PR description and the push advice. The user pushes and opens the pull request. Then the user tells you the PR number, if there is a PR.

## 3. Review exchange

The user gives comments in the PR or in the terminal. For PR comments, read them with the tracker connector, or with `gh pr view <n> --comments` and `gh api repos/<owner>/<repo>/pulls/<n>/comments`.

For each comment:
- **You agree:** correct the code with a new commit. Do not amend or squash the commits that the user can already see. Reply with the commit hash.
- **You disagree:** reply one time with your reasons and the alternative. If the user keeps the comment, do what the user decided, and record the decision in `decisions.md`.
- **The comment gives a convention** (for example "we do not use `unwrap` outside tests"): add it to the note that it changes (`code-style.md`, `commits.md`, `testing.md`, or `decisions.md`). Then you do not need the same comment two times.

If a comment asks for work outside the plan, add it to "New issues" with the status `proposed`.

Write each comment and its result into the section "Review" of the plan. Reply in the PR only after the user approves the replies, or when the user told you to reply directly.

After each round of corrections, do the self-review again (section 1). If the branch is on the remote, push again.

When the user approves the work, go to `kit:workflow/07-close.md`.
