# Onboarding: co-create

Back to `kit:SKILL.md`, section 3.

Use this file when the project has no meaningful code, and you build the project together with the user. Do the steps in this order. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

## 1. Artifacts and commits

Ask the two questions of `kit:workflow/00-onboard-contribute.md`, section 11 (artifacts and commits). Then copy `kit:templates/INDEX.md` and `kit:templates/details.md` into `<notes>`. Fill the fields that you know now. "Mode" is `co-create`.

## 2. Vision

Do a `grill-with-docs` session about the project: its purpose, its users, the conditions that make version 1 complete, and what is out of scope. If the user does not have the `grill-with-docs` skill, recommend it, and use the `grilling` skill in its place.

Write the result to `<notes>/vision.md`. If the location is the notes folder, tell `domain-modeling` to write the glossary and the ADRs into `<notes>` and not into the project root.

## 3. Stack

Propose 2 or 3 stacks (languages, frameworks, build tool, test tool). Give the trade-offs of each in 2 or 3 lines. The user decides. Record the decision in `decisions.md` and the languages in `details.md`.

## 4. Languages and features

For each language of the stack:
1. If `kit:catalog/<language>.md` does not exist, do `kit:workflow/catalog-import.md`.
2. Do `kit:workflow/feature-walkthrough.md` without detection: the project has no code.

## 5. Conventions

Propose the common defaults of each language: formatter, linter, naming, test layout, and a commit format. The user accepts or changes each default. Write `code-style.md`, `commits.md`, and `testing.md` from the answers.

## 6. Project architecture pass

Do the architecture pass of `kit:workflow/04-plan.md` for the full system, not for one feature: the top-level modules, their boundaries, and their interfaces. Write the boundary contract to `<notes>/architecture/system.md`. Each feature contract later uses it.

## 7. Scaffold

The first plan is the scaffold: the build config, the folder layout, the formatter and linter config, and one test that passes. Do it through the normal work loop, from the step "Plan" (`kit:SKILL.md`, section 5).

## 8. Tracker and tools

Do `kit:workflow/tools-check.md`.
