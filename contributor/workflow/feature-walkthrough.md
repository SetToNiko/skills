# Feature walk-through

Back to the file that sent you here (onboarding or drift check).

This walk-through writes `<notes>/languages/<name>.md` for one catalog: a language, or a framework such as Compose. The file says which features of the catalog you can use in this project. The knowledge level and the source approve features by default. The user approves the candidates, and can refuse an approved feature in the summary of the onboarding.

Do the walk-through for one language at a time, together with its frameworks. A framework uses the knowledge level and the source of its base language (the field "Builds on" of its `INDEX.md`). Do not ask sections 2 and 3 again for a framework. Its candidates join the candidate list of the language, with the catalog name before the id (for example `compose/derived-state`). Use the rules for questions and checklists in `kit:SKILL.md`, section 1. In setup, do not mark an option as "(Recommended)".

## 1. Get the features

- **Catalog:** `kit:catalog/<name>/features.md`. If the catalog has no `features.md`, use the tiers of `kit:workflow/catalog-import.md`, section 3 (session-only tiers).
- **Detection (contribute mode):** run `kit:scripts/detect-features.sh kit:catalog/<name> <root>`. In the drift check, add the commit `<last>` as the third argument. The output gives the tier, the id, the name, the number of matching lines, and the first match of each detected feature. The script does not read the files of the section "Exclude" of the catalog (build scripts and template files).
- **Authors (contribute mode):** for each detected feature above the basic tier, list the files with matches (`rg -l -e '<Detect regex of the catalog>'`). Get the authors of each file (`git log --follow --format=%an -- <file>`). Compare them with the field "Authors of the user" of `details.md`. A feature that is only in code of other people is "used by others only". It needs no approval (`kit:SKILL.md`, section 1, "Code of other people"). Section 5 shows it as information, not as a candidate.
- **No detection (co-create mode):** the project has no code. No feature is detected.

**In the drift check:** do not ask for the preset or the source again. Use the preset and the source of the language file. Do sections 4 and 5 for the new detected features only. Then go to section 7.

## 2. Select the knowledge level

The knowledge level is the base knowledge of the contributor. An external source (section 3) is a separate add-on to it.

If `~/contributor-skill/defaults/<language>.md` exists, ask the user one question:
- **Use my defaults** (give the preset, the source, and the changes in one line, for example "mid, without `unsafe`")
- **Select a level again**

If the user selects the defaults, the decisions in the defaults file give the state of the features that it lists. Show and ask only about the features that it does not list. Tell the user, in one line, how many features the defaults answered.

If there are no defaults, or the user selects a level again, ask for the preset. Give 3 options. In the description of each preset, give 4 or 5 example ids from the highest tier of the preset. Select ids that a developer of the language knows by name.
- **junior:** knows the basic tier. Examples from the basic tier.
- **mid:** knows the basic and intermediate tiers. Examples from the intermediate tier.
- **senior:** knows all tiers. Examples from the advanced tier.

The user can type a preset and a source in "Other". Example: "junior, and they know the concepts in the PDF files in `~/course`". Then use that preset and that source. Do not ask for them again.

## 3. External sources

Ask the user one question: "Is there an external source of what the contributor knows? Examples: course notes, a syllabus, a list of concepts."
- **No source:** the knowledge level alone gives the default states. Go to section 4.
- **Add a source:** after this answer, ask for the source in chat, as a text question without AskUserQuestion. The source is a path to files or a folder, or a list of concepts. An option cannot carry typed text.
- If the defaults of the user have a source, add a third option: **Use <source of the defaults>**.

If the user typed the source in "Other", use it, and do not ask again.

The source has priority over the knowledge level for each feature that it covers (section 4). If the user gives a source later, keep the level, and do sections 3 to 5 again.

Map the source:

1. Get the text of the source. For PDF files, run `kit:scripts/source-map.sh <output folder> <log> <pdf>...` in the background. It writes the text layer and an OCR of each page, because slides often show code as images. Show its progress (`kit:SKILL.md`, section 1, "Progress"). If the poppler tools or `tesseract` are not on `PATH`, run it with `nix shell nixpkgs#poppler-utils nixpkgs#tesseract -c <command>`. If neither is available, read the PDF with the Read tool (`pages`, 20 pages or fewer in each call). Use the text layer and the OCR text together.
2. If the text is longer than 300 lines, do not read all of it. Write it to a temporary file. For each catalog feature, search the file for the id, the name, and the keywords of the feature (for example `data class` or `suspend`). Read only the lines near each match.
3. Give each catalog feature of the language one state:
   - **known:** the source teaches the feature, or lists it as known. A page or a slide that explains a feature teaches it. The main code example of a page or a slide also teaches each feature that it uses. A use only inside an argument or inside a one-line call is not sufficient. Then the state is "not covered".
   - **not known:** the source says that the contributor does not know the feature, or that the feature is out of scope.
   - **not covered:** the source does not give the feature. If you are not sure, use "not covered".
4. For each feature that is "known" or "not known", keep the evidence: the file and the page, or the line.
5. Make the list of the library APIs of the source:
   1. Get the libraries of the project from its manifests (for example Compose, Room, Retrofit, Firebase, osmdroid in `build.gradle.kts`).
   2. For each library, search the source text for the API names of that library: its classes, functions, annotations, and modifiers. The OCR text has errors, so also search with parts of each name.
   3. Remove the names that the source declares itself (`fun <Name>`, `class <Name>`, for example the screens of an example app). Remove the OCR errors, or replace them with the correct name.
   4. Group the list by library, with the chapters or the pages.
   5. Never report "the source does not show X" before a search with the names of the library of X, and with related names.
6. Write the list to `<notes>/languages/<language>-apis.md`. After the list, add an empty section "Approved later", then an empty section "Refused". Ask the user to review it. The list is long, so use the rule for long lists (`kit:SKILL.md`, section 1, "Checklists"). Show the groups as text, then ask **Accept all** or **Refuse some**.

## 4. Find the default state of each feature

The source has priority over the preset and over the detection. Use this table:

| Feature | Default state |
|---|---|
| The source marks it as "known" | approved, also if its tier is above the preset |
| The source marks it as "not known" | not approved, also if the preset includes its tier |
| Basic tier, and no source or "not covered" | approved |
| Tier in the preset, and no source or "not covered" | approved |
| Tier above the preset, and no source or "not covered" | not approved |

## 5. Show the features

Show the features in this order. If a list is empty, skip it, and tell the user in one line.

1. **Basic, no question.** Show one line: "Basic, approved: fun, val-var, class, …". If the source marks basic features as "not known", show them in a second line: "Basic, not approved by the source: …".
2. **Approved, no question.** The intermediate and advanced features with the default state "approved". Show them as information, one line for each reason: "Approved by the preset mid: data-class, object, …" and "Approved by the source: … (<file>)". In contribute mode, mark each detected feature with its number of matches. Then say in one line: "To refuse one of these features, tell me in the summary."
3. **Used by others only, no question.** In contribute mode, show one line for the detected features that are only in code of other people (section 1). Example: "Used only in code of other people, not approved for you: coroutines (data/PokeViewModel.kt), …". They stay "not approved" for the contributor. The user can approve one in the summary.
4. **Candidate list.** In contribute mode: the detected features with the default state "not approved" that are in code of the user. In co-create mode: all features with the default state "not approved". Use a checklist. The question text is: "These features are not approved. Tick a feature to approve it for this project only. Type other features in 'Other'." One option for each feature. The label is the id. The description is the name and the reason: "above the preset <preset>", or "source: not known, <file and page>". In contribute mode, add the number of matches and the first match (`path:line`).

If the IDE or a project wizard generated the file of the first match, add "(template)" after the match.

Split a long list into more questions: "Candidates (1 of 3)", "Candidates (2 of 3)". Never put two or more features in one option.

**A list with more than 8 features.** Use the rule for long lists (`kit:SKILL.md`, section 1, "Checklists"). In the text list, give one line for each feature, with the id, the name, the reason, and the matches. The options are **Approve none**, or **Approve some** (the user types the ids to approve in "Other"). A typed id is the same as a ticked feature.

**Result:**
- **Approved:** each basic and approved feature, except the ones that the user refuses in the summary. Also each candidate that the user ticked.
- **Not approved:** each feature that the user refuses in the summary (reason "refused"). Also each candidate that the user did not tick (reason "not ticked").
- **Added by the user:** each feature that the user typed in "Other". If an added feature is in the catalog, use its id. If not, give it a new id in the same format.

## 6. Tools

Get the tools for this language and its frameworks from `details.md` (section "Commands") and `code-style.md`: compiler, build tool, formatter, linter, test runner. Do not include a tool that is not for this language (for example a commit hook). The onboarding asks about these tools in a separate step. Use a checklist. The question text is: "These tools are not approved. Tick each tool that I can use." One option for each tool. The description is the command, and the status of the tool in the `tools.md` of the catalog (official, documented, or community), if the catalog lists it.

If the `tools.md` of a catalog has an official tool for formatting or linting that the project does not use, tell the user in one line. Do not add it to the checklist.

A ticked tool is approved. A tool that is not ticked is not approved.

After the approval, run a cheap command of each approved build or test tool, for example `./gradlew --version`. If it fails, tell the user the error. Write the result in the section "Tools" of the language file: "works" or "fails: <reason>".

## 7. Write the language file

Copy `kit:templates/language.md` to `<notes>/languages/<language>.md`. Fill it:
- **Catalog**, **Preset**, **Source of preset**, and **External source**.
- **Tools:** the approved tools, each with its command.
- **Approved features:** the approved ids, grouped by tier. For each id, give the name and the reason: "basic", "preset", "source", or "ticked".
- **Not approved:** the ids that are not approved, with the reason: "refused", "not ticked", "source: not known", "used by others only", or "not offered". "Not offered" is a catalog feature that you did not show in a checklist. Its tier is above the preset, and the detection did not find it. Thus, each feature of the catalog is in "Approved features" or in "Not approved".
- **Added by the user:** the features from "Other".

Add the language file to `INDEX.md`.

In the drift check, do not replace the file. Move each new decision to its section, and add one line for each decision to "Changes", with the date.

## 8. Update the global defaults

Write the preset, the external source, and the decisions of this walk-through to `~/contributor-skill/defaults/<language>.md`. Use the same format as the language file, without the sections "Tools" and "Changes". If the file exists, replace each decision that this walk-through made, and keep the other decisions.

The defaults are only a template for the next project. Never copy a decision from the defaults into an existing project. Never copy a decision from a project into another project.

## Later: a feature that is not approved

During the work, you can need a feature that the language file does not approve. Stop before you use it. Ask the user:
- give the feature, the reason that you need it, and the alternative with approved features (with the cost of the alternative)
- options: **Approve for this project** or **Use the alternative**.

If the user approves it, move it to "Approved features", and add a line to "Changes". Do not change the global defaults.
