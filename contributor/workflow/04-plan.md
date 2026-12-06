# Plan

Back to `kit:SKILL.md`, section 5.

You and the user make a plan together. Both of you follow the plan. You do not write code in this step.

**Where the files go.** Write the plan, the contract, and all artifacts of the planning (glossary terms, ADRs) in `<notes>`. If the field "Artifacts" in `details.md` is `project`, you copy them into the feature branch before the handoff (`kit:workflow/06-review.md`, section 2). Never write them into the checkout of the user.

## 1. Make the plan file

1. Get the next number: the highest number in `<notes>/plans/`, plus 1. Write it with 3 digits: `001`, `002`.
2. Make a slug from the task: lowercase words with hyphens, 4 words or fewer.
3. Copy `kit:templates/plan.md` to `<notes>/plans/<NNN>-<slug>.md`. Fill the header:
   - "Status" is `planning`.
   - "Kind" is `conformity` for a conformity pass (a check of the code against the catalogs). Else it is `change`.
   - "Base branch" is the current branch of the user (`git branch --show-current`). It is always a branch name.
   - "Base commit" stays empty. Implement writes it.
   - "Feature branch": use the branch format of `commits.md` (for example `feat/<slug>`). If `commits.md` gives no branch format, use `contrib/<slug>`.
4. Add the line `| plans/<NNN>-<slug>.md | Plan <NNN>: <title> (<status>) | You work on this plan |` to `INDEX.md`.
5. If "Kind" is `conformity`, go to `kit:workflow/conformity.md`. Do not do the other sections of this file.

## 2. Grill the task

Load the `grill-with-docs` skill. If the user does not have it, recommend it to the user, and load the `grilling` skill in its place.

Grill the task with the user until the goal and the scope are clear. Tell `domain-modeling` to write the glossary and the ADRs in `<notes>`, not in the project root.

During the grilling:
- The grilling skill decides the questions and their order. Ask them one at a time with AskUserQuestion, not in a chat round. Put the recommended answer first, with "(Recommended)". After each answer, compute the next question.
- Write the goal and the out-of-scope items into the plan as soon as the user decides them.
- When the grilling finds work that is outside the task, add it to "New issues" in the plan. Do not create the issue yet.
- Use the push-back rule of `kit:SKILL.md`, section 1.
- Use the rules "Simplicity first" and "Added complexity" of `kit:SKILL.md`, section 1. For each part that the task adds, ask if a part that exists can do the work. Give the simplest version first. Ask about each addition above it.

## 3. Architecture pass

Do the full pass for a **new feature**, or for a change to the structure. For a small change (a bug fix, a small refactor), do only the short pass.

Copy `kit:templates/boundary-contract.md` to `<notes>/architecture/<slug>.md`. Write its path in the field "Contract" of the plan.

**Full pass.** Grill the user about each section of the contract, in this order. Write each section as soon as the user decides it.
1. **Architecture:** the components and how they relate.
2. **Connection points:** read the code at each point before you propose it. Give `path` and `symbol`.
3. **API boundary layers:** for each layer that the feature touches (for example UI, domain, data, network), the interface that the feature uses or adds.
4. **Frozen interfaces:** propose each public symbol at the connection points and at the layer boundaries. The user removes the ones that can change.
5. **Owns:** propose the smallest set of files and folders. New code goes in new files where possible.
6. **Acceptance criteria:** each criterion must be possible to check.

If `architecture/system.md` exists (co-create mode), the feature contract must agree with it. If it does not, tell the user.

**Short pass.** Write only **Owns**, **Frozen interfaces**, and **Acceptance criteria**. Ask the user to approve them in one question.

## 4. Steps

Write the steps into the plan in the format of `kit:templates/plan.md`. Each step is one commit. Each step has a check. The `Owns` of each step is inside the `Owns` of the contract.

A step can connect new code to a library API, for example a parameter type of a theme or a component. Then read the signature of that API before the plan is approved. Use the source, the docs, or a small compile test. Write the type in the step (for example "`Shapes` accepts only `CornerBasedShape`"). Also check that the API is approved in the language file. If it is not, ask the user before you write the step.

## 5. New issues

For each item in "New issues" with the status `proposed`, ask the user: **Create**, **Keep local**, or **Reject**. Ask about several items in one call (4 or fewer in each call). For each "Create", create the issue in the tracker of `tools.md`. Write each issue in STE. Write the link into the plan. Write the new status of each item (`created`, `kept local`, or `rejected`). `kit:workflow/07-close.md` uses this section again for the issues that the review proposes.

## 6. Mode

If the field "Commits" in `details.md` is `maintainer`, use "Single agent", and do not ask (`kit:SKILL.md`, section 1, "Commits"). Otherwise, ask the user:
- **Single agent:** you do the steps one after the other.
- **Parallel:** subagents do the steps of a wave at the same time.

Recommend "Parallel" only if 2 or more waves have 2 or more steps. If not, recommend "Single agent" and give the reason.

For "Parallel":
1. Assign the waves (`kit:reference/parallel-rules.md`, section 2). Write the `Wave:` field of each step.
2. Ask the user for the maximum number of subagents at the same time. Offer the value of the field "Max subagents" in `details.md` as the first option, if it has a value. Write the answer into the plan and into `details.md`.

For "Single agent", give each step its own wave, in order.

## 7. Approve

First, check the base branch. Other people can merge into it during the planning. Run `git fetch origin <base branch>`. If `origin/<base branch>` is not the commit of "Checked at commit" in `details.md`, do steps 4 to 7 of `kit:workflow/02-drift-check.md`. If a change touches the plan (a connection point, an owned file, or a dependency), tell the user, and change the plan before the approval. Also do this check during the grilling if the user tells you about a merge.

Show the user the plan in 15 lines or fewer: the goal, the contract (Owns and Frozen interfaces), the steps, and the mode. Ask the user to approve it.

When the user approves:
- Write the date into "Approved by the user on" in the contract.
- Set "Status" to `active`. Add "plan approved" to the log.
- Go to `kit:workflow/05-implement.md`.
