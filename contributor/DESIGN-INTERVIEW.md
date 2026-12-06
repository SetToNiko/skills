# Contributor skill: design interview

A log of the design decisions for the `contributor` skill, recorded during the grilling session that started on 2026-11-28. Each entry gives the question, the answer, and any notes.

## Decisions

### Q1: Who plays the contributor?
**Answer:** The agent is the contributor. The user is the maintainer of an existing project, or the co-author of a new one.
**Why:** The other reading (the agent coaches the user to contribute) overlaps with the `mentor` skill.

### Q2: What problem does it fix?
**Answer:** The agent acts as a **peer**, not as a tool that carries out orders. It has opinions, pushes back, proposes work and follows the project's norms.
**Addition from the user:** The agent records the project's characteristics (architecture, formatting, code style, commit style and others) in Markdown **project notes**. It reads them again later, so it does not have to re-derive the project, and it keeps its context light.

### Q3: Where do the project notes live?
**Answer:** Outside the project repo, at `~/.claude/contributor/projects/<project>/`.
**Why:** The project repo stays clean. This matters most in projects the user does not own. See [ADR 0001](docs/adr/0001-project-notes-outside-the-repo.md).

### Q4: How is the `<project>` folder named?
**Answer:** The name comes from the project's git repo. If no git or GitHub repo is available, the name is the project's root folder name. The absolute path of the project is never part of the folder name.
**Addition from the user:** The absolute path goes into a details file about the project, which the contributor writes after its first exploration of the project.

### Q5: What form does the git-derived name take?
**Answer:** `<owner>-<repo>`, for example `SetToNiko-skills`.
**Collision rule (recommended, accepted with the answer):** When a name already exists and the absolute path and remote stored in that project's details file differ, the contributor appends a suffix (`skills-2`) and tells the user.

### Q6: How are the project notes split into files?
**Answer:** One file per topic, with an `INDEX.md` that the contributor always reads first (one line per file and when to read it). `INDEX.md` and `details.md` always exist. The other topic files are created only when there is something to write.
Proposed topic files: `details.md` (absolute path, remote, languages, build and test commands, first-explored date), `architecture.md`, `code-style.md`, `commits.md`, `testing.md`, `decisions.md`.
**Addition from the user:** One file per language the contributor must know about. Each language file records:
- the tools the contributor can use for that language;
- the concepts and language features the contributor knows, and the ones it does not know;
- the rule that the contributor asks the user **before** it uses a concept or language feature that it is not supposed to know.

### Q7: Where does the "known / not known" concept list come from?
> **Superseded in part by Q32–Q33:** the persona profile is per project, not shared.

**Answer:** Both sources:
- a **persona profile**, which sets what the contributor knows and is shared across projects;
- the **project language file**, which sets what the project allows.

The contributor asks the user when a concept fails either list.
**Addition from the user (feature approval walk-through):** During the first exploration of a project, the contributor walks the user through each language feature it detected and asks for approval to use each one. It does not continue until this is done. The user can also add more features to the list.

### Q8: How fine-grained is the feature walk-through?
> **Superseded in part by test run 1 (note 2 and the update pass):** a tick changes the default state of an item. Approved lists: tick = refuse. Candidate lists and tools: tick = approve.

**Answer:** Basic features (control flow, functions, classes, standard collections) are approved automatically and only listed for the user to see. Intermediate and advanced features are put to the user one group at a time.
**Addition from the user:** The user approves features by ticking them in a checklist, not by typing them out. Ticked = approved.
**Constraint (Claude Code):** `AskUserQuestion` with `multiSelect` shows at most 4 options per question and 4 questions per call. A group with more than 4 detected features is split across several questions. The automatic "Other" field is where the user adds features that were not detected.

### Q9: Where do the feature tiers come from?
**Answer:** A catalog that ships with the skill, `contributor/catalog/<language>.md`. Each catalog lists the features by tier and how to detect each one. A language without a catalog falls back to tiers that the model generates, and the contributor offers to save those as a new catalog file.

### Q10: Which catalogs ship in the first version?
**Answer:** Rust, Kotlin, TypeScript, JavaScript, HTML, CSS, Python.
**Addition from the user:** When the contributor meets a language that has no catalog, it asks the user whether to import a catalog for it and add it to the skill. It does not continue until the user answers. (This replaces the silent fallback to model-generated tiers from Q9.)

### Q11: Where does an imported catalog come from?
**Answer:** The model writes it in the catalog format, using the language's official docs or reference as a source when it can reach them. It shows the user the draft, then saves it to `contributor/catalog/<language>.md` in the skills repo.
**If the user declines the import (recommended, not explicitly confirmed):** The contributor uses tiers for this session only, saves nothing, and still runs the walk-through.

### Q12: How is the persona profile created and grown?
> **Superseded in part by Q32–Q33:** promotion is removed. Global defaults are only a starting template.

**Answer:** The user picks a preset (junior, mid or senior) for each language, then fine-tunes it with the checklist. A feature approved in a project can be **promoted** into the profile: the contributor asks "approve for this project only, or learn it everywhere?"
**Open detail:** The exact mapping from preset to tiers. Proposed: junior = basic; mid = basic + intermediate; senior = all tiers.

### Q13: One skill or two?
**Answer:** One skill with two entry modes and one shared work loop. The skill detects the mode (a repo without meaningful code means co-create) and confirms it with the user.
- **Contribute:** explore the repo → write the project notes → feature walk-through → work loop.
- **Co-create:** discuss the vision and the stack → choose the languages and approve their features up front → scaffold → work loop.

### Q14: Who picks the work?
**Answer:** The contributor proposes 2–4 candidate tasks, drawn from open issues, TODOs, gaps it found during exploration, and the user's goals. The user chooses one or assigns their own.
**Addition from the user (shared plan):** Before any implementation, the user and the contributor build a plan together for the chosen feature or change. Both follow the plan. While they plan, they can create more issues or clarify the work before they proceed.
Work loop so far: propose → choose → **plan together** → implement → …

### Q15: Where do the plan and the new issues live?
**Answer:** The plan stays local in the project notes (`plans/<NNN>-<slug>.md`, with a checklist of steps). Each new issue goes to the user's task tracker after the user confirms it.
**Addition from the user (trackers and integrations):**
- The tracker can be GitHub, Jira, Linear or any other. The contributor asks the user which one they use.
- The contributor recommends that the user add the Claude plugin or connector for that tracker.
- Likewise, when the project uses Figma or another tool that has an MCP server, plugin or connector for Claude, the contributor recommends adding it before it continues.
- Projects with no tracker: a local `issues.md` in the project notes (assumed from the recommendation).

### Q16: When does the contributor check for trackers and integrations?
**Answer:** Once, during onboarding. The contributor:
1. looks for signals in the repo (Figma links, Jira keys in commits or branches, Linear URLs, `.github/`);
2. checks which connectors the session already has;
3. asks only about the gaps;
4. records the answers in `tools.md` in the project notes.

A later session asks again only when a connector recorded in `tools.md` is no longer available.

### Q17: What happens in a returning session?
**Answer:** A quick drift check, then the work loop. `details.md` stores the commit hash the notes were last checked against. On re-entry the contributor diffs from that commit (config files, manifests, new file extensions, commit log). When something relevant changed, it shows a short summary and updates the affected notes. A new language or new advanced features trigger the checklist walk-through only for what is new. Otherwise it continues silently.

### Q18: How does the contributor deliver its work?
**Answer:** A git worktree per plan (`../<repo>-contrib-<slug>`) on its own branch, so the user's checkout is never touched. One commit per plan step, following `commits.md`. The contributor pushes or opens a PR/MR only after the user confirms. The PR description comes from the plan's summary.
Work loop so far: propose → choose → plan together → implement in a worktree (one commit per step) → …

### Q19: How does review work?
**Answer:** All three parts:
1. **Self-review before handoff.** The contributor runs the project's lint, format and test commands from `details.md`, runs `/code-review` on its own diff, and fixes what it finds.
2. **Peer review exchange.** The user reviews in PR comments or in the terminal. The contributor fixes each comment, or pushes back with reasons when it disagrees. Each fix is a new commit; nothing is amended away.
3. **Lessons recorded.** A convention stated in review goes into the matching project note (`code-style.md`, `decisions.md`).

Work loop so far: propose → choose → plan together → implement in a worktree → self-review → hand off → review exchange → …

### Q20: How does a loop end?
**Answer:** The user merges, as maintainer. After the merge, the contributor:
1. removes the worktree and the local branch;
2. marks the plan `done` and keeps it as history;
3. closes or updates the linked issue in the tracker, after the user confirms;
4. updates the drift-check commit hash in `details.md`;
5. offers the next task proposals, or stops.

**Full work loop:** propose → choose → plan together → implement in a worktree → self-review → hand off → review exchange → user merges → clean up → propose again.

### Q21: How strong is the peer behavior?
**Answer:** Four rules:
- **Pushback:** disagree openly with reasons, once. When overruled, comply and record the decision in `decisions.md`.
- **Scope:** never fix out-of-plan problems silently. Propose them as a new issue or a plan addition.
- **Uncertainty:** say what it does not know yet; ask or explore. Never guess with confidence.
- **Tone:** direct and collegial, no flattery, no unrequested apologies.

**Addition from the user (writing style):** The contributor must always use the `asd-ste100` skill for all its writing: output, chat, docs, code comments, and the rest.

### Q22: What happens when STE100 conflicts with project conventions?
**Answer:** The project's format and language win. STE governs the English sentences inside that format.
- Commits keep the project's format (for example a `feat(parser):` prefix); the text is STE.
- Docs and comments in another language stay in that language.
- Doc-comment formats (rustdoc sections, JSDoc tags, docstring styles) stay; the sentences inside them are STE.
- Chat with the user and the contributor's own project notes are always STE.

### Q23: How is the skill invoked?
**Answer:** Only manually, with `/contributor`. The agent recommends that the user activate it when it fits, but it never activates the skill itself. There are no arguments. When it starts, the contributor checks whether its artifacts exist for the current project. If they do not, it runs the setup (onboarding). If they do, it runs the drift check (Q17) and resumes.

### Q24: How does the agent know to recommend `/contributor`?
**Answer:** The skill sets `disable-model-invocation: true`, so it can never start by itself. A one-line rule in the global `~/.claude/CLAUDE.md` tells the agent to recommend `/contributor` when the user starts feature work in a repo. The skill's README documents this line as an install step.

### Q25: Which existing skills does the contributor call?
**Answer:**
- **Planning together:** `grill-with-docs`. When it is not installed, the contributor recommends installing it and falls back to `grilling`.
- **`domain-modeling`** (via `grill-with-docs`): reads and offers glossary terms and ADRs.
- **`refactor-kit`:** recommended when a task turns out to be a large restructure (accepted with the mapping).
- **`asd-ste100`:** always, with `ste-lint.py` run during self-review (accepted with the mapping).
- **`code-review`:** in self-review (accepted with the mapping).
- **`mentor`:** not used (accepted with the mapping).

**Addition from the user (artifact location consent):** The contributor asks the user whether its artifacts (glossary, ADRs, plans and other skill artifacts) go **in the project** or in the `<project>` notes folder. **Nothing is added to the project unless the user says it is okay.** Note: `domain-modeling` writes `GLOSSARY.md` and `docs/adr/` at the repo root by default, so the contributor must redirect them when the user picks the notes folder.

**Addition from the user (architecture pass):** For a new feature, after `domain-modeling`, a dedicated **architecture grilling pass** locks down:
- the feature's architecture;
- how it connects to the existing codebase;
- the API boundary layers.

The result gives the contributor the criteria to respect and the boundaries to work within. Purpose: the user can work on a separate feature while the contributor works, and trust that the contributor will not make breaking changes to other parts of the codebase.

**Addition from the user (execution modes):** The contributor works in **single-agent** mode or in **multi-agent parallel** mode, like `refactor-kit`.

### Q26: How fine-grained is the artifact-location consent?
**Answer:** One question per project, during onboarding: project, or the `<project>` notes folder. The answer covers all artifact types and is recorded in `details.md`. The project notes themselves always stay in the notes folder (Q3).
**Later changes:** If the user changes their mind, the user and the contributor agree on what moves into the project (or out of it). The contributor records the result in its `<project>` notes.

### Q27: What does the architecture pass produce?
**Answer:** One **boundary contract** per feature, `architecture/<slug>.md`, stored in the location chosen in Q26. Sections:
1. **Architecture:** the components and how they relate.
2. **Connection points:** the existing code the feature calls or plugs into.
3. **Frozen interfaces:** the public APIs, types, schemas and endpoints the contributor must not change (file + symbol).
4. **Owns:** the files and folders the contributor may change (`refactor-kit` format).
5. **Acceptance criteria:** the checkable conditions for "done".

**Enforcement:** Self-review gains a boundary check. A script fails on any changed file outside **Owns** and flags changes to **Frozen interfaces**.
**Addition from the user (crossing a boundary):** When the contributor must cross a boundary, it stops and gives the user:
- **why** it must cross the boundary;
- a **before and after** of the intended change;
- a **usage guide**: how a future user of this code would have to interact with it after the change.

The user must approve before the contributor continues.

### Q28: How does multi-agent parallel mode work?
**Answer:** Adapted from `refactor-kit`:
- Each plan step has `Owns:` (a subset of the contract's **Owns**), `Depends:` and `Wave:`. No two steps in a wave own the same file.
- The contributor session is the coordinator. It runs one subagent per step, each in its own worktree branched from the feature branch, and merges each finished step into the feature branch.
- Each subagent runs the boundary check against its step's `Owns`.
- Single-agent mode is the same plan with one step per wave, run by the session itself.
- The mode is chosen per plan, at the end of "plan together". The contributor recommends parallel mode only when the steps split cleanly into waves.
- The contributor ships its **own adapted copy** of the wave scripts, so it does not depend on `refactor-kit`.

**Addition from the user:** The contributor asks the user for the **maximum number of subagents** allowed to run at the same time.

### Q29: When is the subagent maximum asked?
**Answer:** Each time parallel mode is chosen for a plan. The question offers the last value as the default. The value is stored in `details.md`.

### Q30: How does co-create onboarding run?
**Answer:**
1. **Vision:** `grill-with-docs` on purpose, users, "v1 done", and what is out of scope → `vision.md`.
2. **Stack:** the contributor proposes options with trade-offs; the user decides.
3. **Feature approval:** for each chosen language, the persona profile with the walk-through (no detection).
4. **Conventions:** `code-style.md` and `commits.md`, from the user's answers, with common language defaults proposed.
5. **Project architecture pass:** top-level modules and their boundaries.
6. **Scaffold:** the minimal skeleton as the first plan, in a worktree, with normal review.
7. **Tracker and tools** (Q16).

Then the normal work loop.

### Q31: How does contribute onboarding run?
**Answer:**
1. **Persona check:** create the persona profile if none exists (once, globally).
2. **Artifact location** (Q26).
3. **Exploration** by a read-only subagent: README, CONTRIBUTING.md, manifests, configs, layout, recent commits → `details.md` and topic notes. An existing glossary or ADRs are read, not copied.
4. **Unknown languages:** offer a catalog import (Q10–Q11).
5. **Feature walk-through** per language, with promotion offers (Q7, Q8, Q12).
6. **Tracker and tools** (Q16).
7. **Summary** for the user to correct before any work starts.

Then the work loop.

### Q32: Preset mapping and profile storage
**Answer:** junior = basic; mid = basic + intermediate; senior = all tiers (accepted).
**Change from the user:** The profile is stored as **one file per language per project**, not shared across projects. Redundant information is acceptable. Reason: learnings must not bleed between projects, because that could break per-project restrictions.
**Conflict to resolve:** This contradicts the shared persona profile (Q7) and promotion (Q12). See Q33.

### Q33: What remains global?
**Answer:** Only **global defaults**, used as a starting template. One global file per language remembers the user's last preset choice and fine-tuning (for example "Rust: mid, minus `unsafe`"). At a new project's onboarding, it is offered as the default and **copied** into that project. After the copy, the two never sync again. Nothing flows back from a project to the defaults.
**Supersedes:** the shared persona profile in Q7 and promotion in Q12. Each project's language file merges the persona's knowledge and the project's restrictions in one place.

### Q34: Which hosts?
**Answer:** Claude Code only. The skill uses `AskUserQuestion`, subagents, worktrees, `/code-review`, connectors and `~/.claude/` paths freely. Portability can come later.

### Q35: How is the skill folder laid out?
**Answer:** A short router in `SKILL.md` and one workflow file per phase, loaded only when that phase runs:
```
contributor/
├── SKILL.md                  ← router + core peer rules + STE rule
├── README.md                 ← install steps (link, CLAUDE.md recommend line)
├── GLOSSARY.md, DESIGN-INTERVIEW.md, docs/adr/
├── workflow/                 ← 00-onboard-contribute, 01-onboard-cocreate, 02-drift-check,
│                               03-propose, 04-plan, 05-implement, 06-review, 07-close,
│                               boundary-crossing
├── catalog/                  ← rust, kotlin, typescript, javascript, html, css, python, FORMAT.md
├── templates/                ← INDEX, details, language file, tools, plan, boundary contract
├── agents/                   ← explorer (read-only), implementer (one wave step)
└── scripts/                  ← boundary-check.sh, adapted wave scripts
```
**Repo conventions (from the skills repo README):** an **original** skill. `~/.claude/skills/contributor` links to this folder, and a row is added to the repo README table.

### Q36: How is the skill built and tested?
**Answer:** Phase by phase, each phase tested on a real project: contribute mode on `~/bajoding/a26-420-5gm-bb-tp2-group-8` (Kotlin/Android; changed from `tp-maint-log` by the user), co-create mode on a fresh scratch repo. Build order:
1. router + onboarding + notes
2. feature walk-through + catalogs
3. plan + architecture pass
4. implement (single agent)
5. review + boundary check
6. parallel waves

Formal evals with `skill-creator` can come later.

## Assumed defaults (not asked; correct if wrong)

- Global defaults live at `~/.claude/contributor/defaults/<language>.md`.
- The skill starts at version `0.1.0` in its frontmatter `metadata`.
- The STE linter (`asd-ste100/scripts/ste-lint.py`) runs on the contributor's notes, plans, PR descriptions and issue text during self-review.
- **Artifacts in project mode (decided during the build):** during the work, all artifacts (plans, contracts, glossary terms, ADRs) are written in the notes folder. In project mode, the contributor copies them into the feature branch in one commit before the handoff: the plan and the contract go to `docs/contributor/`, and the glossary and ADRs go where `domain-modeling` puts them. Reason: the plan changes during the work, and the checkout of the user must not change (Q18).
- **Merge of parallel steps (decided during the build):** the implementer makes the one commit of its step. `wave-merge.sh` rebases the step branch on the feature branch and fast-forwards, so the history stays linear with one commit for each step. (`refactor-kit` uses merge commits instead.)
- **Basic features:** all basic features of the catalog are approved, also the ones that the detection did not find.

## Additions after version 0.1.0

- **Test mode (asked by the user, 2026-11-29):** `/contributor test [<phase>]` runs one phase in the sandbox `~/.claude/contributor-test/` and publishes nothing. It records the problems of the skill in `REPORT.md`, and at the end it asks to delete or keep the sandbox. This is the one exception to Q23 (no arguments). It is for the development of the skill.

## Open questions

None. The interview is complete, pending the user's confirmation.


## Test run 1 (2026-11-29): changes

Notes from the user during `/contributor test` on `a26-420-5gm-bb-tp2-group-8`. Logged during the run. Applied in the update pass on 2026-11-29, together with the problems of `docs/test-runs/2026-11-29-run-1.md`.

1. **No "(Recommended)" label in setup questions.** In the setup phase, the questions must not mark an option as "(Recommended)". The user decides from the text that the skill already shows. Fix: a rule in `SKILL.md` (Questions) and in the setup files: do not add "(Recommended)" to an option label, and do not put the recommended option first because it is recommended. Scope: setup only (section 3 of `SKILL.md` and the files it calls). The user extends it to other phases when needed.
2. **Checklists: tick to refuse, not tick to approve.** In the course step (preset from a source), the skill told the user to untick a feature to refuse it. That is a double negative. New rule: each option starts unticked (as now), and the user ticks the features to **refuse**. A feature that is not ticked is approved. **This reverses Q8** ("ticked = approved"). Scope: the feature-approval checklists of the walk-through (`feature-walkthrough.md`, sections 4 and "Later" do not use checklists). To confirm at the update pass: the tools checklist (section 5) uses the same rule.
3. **An external source has priority.** When the user gives an external source about what the contributor knows or does not know (course notes, a syllabus, a list), the source has priority over the preset tiers and over detection. A feature that the source marks as known is approved, also if its tier is above the preset. A feature that the source marks as not known is not approved, also if the preset includes it. Only a feature that the source does not cover follows the preset. (Merge with report problems 5 and 6: a preset option "custom: from a source", and one rule for "Approved features".) Open detail for the update pass: a feature outside the source and above the preset, but detected in the code, is still a checklist candidate.
4. **Show examples for each preset.** The preset question (junior, mid, senior) gave no examples. Each option must show a short list of example features of its tiers, from the catalog of the language (for example 4 or 5 ids). Fix: `feature-walkthrough.md`, section 2.

### Decisions of the update pass (2026-11-29)

- **Tick rule (notes 2 and 3, report problem 7).** A checklist option always starts unticked, so a tick changes the default state of an item. The question text gives the default and what a tick does.
  - **Approved list** (preset tiers and features that the source marks as known): tick = refuse. This is note 2.
  - **Candidate list** (detected features above the preset that the source does not cover, and features that the source marks as not known): tick = approve. Decided by the user: a feature above the preset never becomes approved through silence.
  - **Tools checklist:** tick = approve. Decided by the user. This answers the open detail of note 2.
- **Open detail of note 3:** confirmed. A detected feature that is outside the source and above the preset is a candidate.
- **One rule for "Approved features" (report problems 5 and 6):** `feature-walkthrough.md`, section 4, has a table of default states. The approved list shows all features with the default "approved", also the features that the detection did not find.
- **"Not approved" (report problem 8):** each catalog feature is in "Approved features" or in "Not approved", with a reason. "Not offered" is the reason for a feature above the preset that the detection did not find.
- **Checkout state (report problem 3):** the explorer reads only committed files at `HEAD`. If the checkout is not on the default branch, the session asks the user to continue or stop. `details.md` records the branch.
- **Parent folder (report problem 1):** `project-key.sh` gives `status=multi` when the folder is not a git repository and two or more child folders are.
- **Detection (report problem 4):** catalogs have an optional section "Exclude" with globs of file names. The Kotlin catalog excludes `*.gradle.kts` and `Example*Test.kt`.

## Simplicity first (the user, 2026-12-05)

- **Request:** simplicity is always the first and most important priority. When the user wants to add complexity (contribute or co-create mode), the skill does a grilling session to clarify the requirements, and plans to reduce the added complexity as much as possible.
- **Applied:** `SKILL.md`, section 1, rules "Simplicity first" and "Added complexity" (top of the section). `workflow/04-plan.md`, section 2, one line that links to them.
- **Context:** project `BdeB-Org-a26-420-5gm-bb-tp2-group-8`, plan 016. Two Firestore collections (`users`, `Player`) held the same person.

## Function or API (the user, 2026-12-05)

- **Request:** before the skill writes a function, it compares it with an API of a family that the project already uses (osmdroid, for example). Lines of code are the proxy for simplicity. The skill shows the options and asks the user.
- **Applied:** `SKILL.md`, section 1, rule "Function or API" (after "Language features").
- **Test:** `timeAgo` (own function with plurals, 43 lines) against `DateUtils.getRelativeTimeSpanString` (7 lines). The user selected `DateUtils`.

## Skill update at start (the user, 2026-12-05)

- **Request:** each time the skill starts, it pulls its own repo, so that each machine has the newest skill. It skips the pull when the skill repo is not on `main`.
- **Applied:** `SKILL.md`, section 2, paragraph "Skill update" before step 1. The pull is `--ff-only`. A failed pull does not stop the session.
- **Context:** the user moves sessions between machines. Notes already pull at the start (`workflow/notes-sync.md`, section 2) and push at each save point.
