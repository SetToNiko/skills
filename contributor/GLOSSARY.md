# Contributor

A skill in which the agent acts as a peer developer who contributes to the user's project, or co-authors a new one with the user.

## Language

**Contributor**:
The role the agent plays: a peer developer who takes initiative and follows the project's norms.
_Avoid_: assistant, helper

**Maintainer**:
The user, in the role of owner or lead of the project the contributor works on.
_Avoid_: client, owner

**Project notes**:
The Markdown files in which the contributor records a project's characteristics (architecture, formatting, code style, commit style and others), stored outside the project repo.
_Avoid_: memory, cache, docs

**Persona profile**:
The set of language concepts the contributor knows in one project, kept in that project's language files. It is never shared between projects.
_Avoid_: skill level, knowledge base

**Global defaults**:
The user's last preset choice and fine-tuning for each language. They are copied into a new project at onboarding, as a starting template, and never synced again.
_Avoid_: global profile, promotion

**Language file**:
The project note for one language. It lists the tools the contributor can use for that language and the language features the project allows.
_Avoid_: language config

**Architecture pass**:
A grilling pass, after domain modeling, that locks down a new feature's architecture, its connections to the codebase, and its API boundaries before implementation.
_Avoid_: design review

**Boundary contract**:
The output of the architecture pass. It fixes what the contributor owns, which interfaces are frozen, and the acceptance criteria for one feature.
_Avoid_: spec, design doc

**Boundary crossing**:
A change outside the contract's owned files, or to a frozen interface. It needs the user's approval, given after the contributor shows the reason, a before and after, and a usage guide.
_Avoid_: exception, override

**Feature approval**:
The user's explicit permission for the contributor to use a language feature in a project.
_Avoid_: whitelist, allowlist

**Catalog**:
The general description of one language or one framework, as its creators and maintainers document it, in `catalog/<name>/`. It is the same for all projects.
_Avoid_: profile, ruleset

**Facet**:
One file of a catalog, for one kind of content: features, style, organization, tools, or practices. A reader loads only the facet that it needs.
_Avoid_: section, chapter

**Framework catalog**:
A catalog for a platform or a library with its own documented rules, for example Android or Compose. It builds on a language catalog, and it does not repeat its rules.
_Avoid_: plugin catalog, extension

**Discovery**:
The first part of the contribute setup. The contributor learns the project (branches, conventions, languages, features, tools) and asks the user no question.
_Avoid_: scan (alone), analysis

**Conformity pass**:
A work-loop task that checks the code of the user against the catalog rules. It gives a report, and it changes no code.
_Avoid_: audit, lint pass

**Accepted deviation**:
A catalog rule that the user marks as not for this project, with a reason. Conformity passes and reviews skip it.
_Avoid_: exception, waiver

**Work folder**:
The folder where the contributor writes the code of a plan: a separate worktree, or the checkout of the user. The plan field "Worktree" gives its path.
_Avoid_: feature worktree (only for a separate worktree)

**Base branch**:
The branch that gets the merge of a plan, for example `main`. It is always a branch name.
_Avoid_: base (alone)

**Base commit**:
The commit where a plan starts. The boundary check compares the work with it.
_Avoid_: base branch

**Code of other people**:
Code that a teammate or another person wrote. The contributor does not change it without a request of the user, and its language features need no approval.
_Avoid_: foreign code, third-party code
