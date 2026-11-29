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
