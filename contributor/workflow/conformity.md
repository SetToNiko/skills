# Conformity pass

Back to `kit:workflow/04-plan.md`, section 1.

A conformity pass compares the code of the user with the facets of the catalogs of the project (`kit:catalog/FORMAT.md`). It gives a report, and the user selects what happens to the findings. The pass changes no code. A correction is normal work in a later plan.

The pass uses the work loop with three changes. It has a short Plan (section 1), Run in place of Implement (section 2), and Select in place of Review (section 4). Close is the normal Close, without the merge and the clean-up of branches.

## 1. Short plan

The plan file exists (`kit:workflow/04-plan.md`, section 1), with "Kind" `conformity`. Do not do the grilling, the architecture pass, or the steps. Ask the user about the scope in one call. Give the default first:
- **Catalogs:** all catalogs of the project (`details.md`, section "Languages and frameworks"), or some of them.
- **Facets:** `style`, `organization`, and `practices` (the rules), plus `tools` (a list of the official tools that the project does not use). Or some of them.
- **Folders:** all folders of the project, or some of them.
- **Runs:** one run, or two runs for a thorough pass. One run finds the clear violations. A second run finds about 10% more of the `recommended` findings, at double cost (`kit:docs/measurements/2026-11-30-code-size/`).

Write the scope into the section "Goal" of the plan. Set "Status" to `active`.

## 2. Run

Show the progress of each long step (`kit:SKILL.md`, section 1, "Progress").

1. **Accepted deviations.** Read `<notes>/conformity.md`. If it does not exist, copy `kit:templates/conformity.md` to it, and add it to `INDEX.md`. A rule in the section "Accepted" is not checked.
2. **The files of the user.** Get the author names from `details.md`, field "Authors of the user". Run `kit:scripts/user-files.sh <root> --authors "<name>|<name>" <catalog folder>...` for the catalogs of the scope. It lists the files where the user wrote most of the lines, in parts of at most 3,000 lines. Keep only the folders of the scope. Code of other people is not part of the pass (`kit:SKILL.md`, section 1, "Code of other people").
3. **Mechanical rules.** For each catalog of the scope, run `kit:scripts/check-rules.sh <catalog folder> <root> --files <list> --max 50`, with `--facet` for each facet of the scope.
4. **Review rules.** For each catalog, each facet file of the scope, and each part, start one `general-purpose` subagent in the background. With two runs, start two. Give each subagent:
   - the rules of the facet file with `Check: review`, without the rules of the section "Accepted"
   - the paths of the files of the part
   - the notes `code-style.md` and `decisions.md`, with this rule: "The project notes win over the catalog. Do not report a rule that the project notes contradict."
   - for a language catalog: the rules with `Overrides:` of the framework catalogs of the project. Add this rule: "A framework rule with `Overrides:` replaces the language rule for the code that it covers. Do not report the language rule there."
   - this task: "Report each place where the code breaks a rule of the list. Use only the rules of the list. Do not change any file. Reply with one line for each finding: `<rule id> | <path> | <line> | <reason in 10 words or fewer>`, or `none`."

   Progress: before the subagents start, write `PROGRESS 0 <n> started` to the progress log (`<n>` is the number of subagents). Each time a subagent completes, write `PROGRESS <k> <n> <catalog>/<facet>`. After the last one, write `DONE`. A subagent does not write the log itself.
5. **Merge.** Put the findings of step 3 and step 4 together.
   - Two findings with the same rule, the same file, and lines within 3 lines of each other are one finding.
   - Two findings of different rules on the same line with the same reason are one finding. Keep the more specific rule: the mechanical rule, or the rule with the narrower text.
   - Remove the rules of the section "Accepted". Add the level of each rule from its catalog file.
   - Check each group against its source section. A finding can be probably wrong: the rule lacks an exception of its source, or a framework rule overrides it. Move such a finding to a separate list "To check", with the reason. Record each catalog gap for a later catalog update.
6. **Tools.** If `tools` is in the scope: compare the `tools.md` of each catalog with `details.md` (section "Commands") and the language files. List each `official` tool for formatting, linting, or testing that the project does not use. This is information only.

## 3. Report

Write `<notes>/conformity/<YYYY-MM-DD>.md`:
- The header: the date, the commit (`git rev-parse HEAD`), the scope, the number of files, lines, and parts, and the number of runs.
- A summary table: for each catalog, the number of findings of the level `required` and of the level `recommended`.
- For each catalog, one group for each rule with findings. The `required` groups come first. Each group has a number, the rule id, the rule text, the source link, and the locations (`path:line` and the reason).
- One line under the `recommended` groups: "One run can miss some `recommended` findings." (With two runs: "Two runs can miss some `recommended` findings.")
- The list "To check" of section 2, step 5, with the reason of each finding. These findings are not in the groups.
- The tools list of section 2, step 6.

Add a line for the report to `<notes>/conformity.md`, section "Reports". Make a save point of the notes.

## 4. Select

Give the user the summary table and the list of the groups. Each group gets one line: the number, the rule id, the level, and the number of findings. Then ask one question:
- **All `required` groups to a correction plan:** the other groups get nothing.
- **Select for each group:** the user types the choices in "Other", for example `plan 1, 3; issue 2; accept 5 (we keep short KDoc)`. A group that the user does not name gets nothing.
- **Nothing now:** the report stays in the notes.

Then do the choices:
- **plan:** add one candidate task "Correct <rule ids>" to `<notes>/plans/<NNN>-<slug>.md`, section "New issues", with the status `proposed` and the path of the report. Add the list "To check" to the task, so that the planning decides each of these findings. The user can start the task in Propose (`kit:workflow/03-propose.md`) as normal work.
- **issue:** create one tracker issue for each group, with the rule, the source link, and the locations. Ask before you create it, as `tools.md`, field "Status changes", and `kit:SKILL.md` ("Publish only with approval") say. Write the link into the report.
- **accept:** add the rule to `<notes>/conformity.md`, section "Accepted", with the reason of the user and the date. If the user gives no reason, ask for it in chat.

## 5. Close

Set the plan "Status" to `done`. Add "conformity pass done" and the path of the report to the log. In `INDEX.md`, change the line of the plan to the status `done`. Then do `kit:workflow/07-close.md`, section 3 (Next).
