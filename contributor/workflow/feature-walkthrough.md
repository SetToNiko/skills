# Feature walk-through

Back to the file that sent you here (onboarding or drift check).

This walk-through writes `<notes>/languages/<language>.md` for one language. The file says which features of the language you can use in this project. The user approves each feature that is not basic.

Do the walk-through for one language at a time.

## 1. Get the features

- **Catalog:** `kit:catalog/<language>.md`. If the language has no catalog, use the tiers of `kit:workflow/catalog-import.md`, section 4 (session-only tiers).
- **Detection (contribute mode):** run `kit:scripts/detect-features.sh kit:catalog/<language>.md <root>`. In the drift check, add the commit `<last>` as the third argument. The output gives the tier, the id, the name, the number of matching lines, and the first match of each detected feature.
- **No detection (co-create mode):** the project has no code. Use all features of the catalog.

The **candidates** are the detected features (contribute mode) or all features (co-create mode).

## 2. Select the preset

If `~/.claude/contributor/defaults/<language>.md` exists, ask the user one question:
- **Use my defaults** (give the preset and the changes in one line, for example "mid, without `unsafe`")
- **Select a preset again**

If the user selects the defaults, the decisions in the defaults file answer the candidates that it lists. Ask only about the candidates that it does not list. Tell the user, in one line, how many candidates the defaults answered.

If there are no defaults, or the user selects a preset again, ask for the preset:
- **junior:** knows the basic tier.
- **mid:** knows the basic and intermediate tiers.
- **senior:** knows all tiers.

## 3. Basic tier

Approve each basic feature of the catalog without a question, also the features that the detection did not find. Show the list to the user in one line: "Basic, approved: fun, val-var, class, …".

## 4. Intermediate and advanced tiers

For each tier, show the candidates as a checklist. Use AskUserQuestion with `multiSelect: true`:
- One option for each candidate. The label is the id. The description is the name, the number of matches, and the first match (`path:line`). In co-create mode, the description is the name only.
- 4 options or fewer in each question, and 4 questions or fewer in each call. Split a long tier into more questions: "Intermediate (1 of 3)", "Intermediate (2 of 3)".
- In the question text, tell the user to tick each feature that you can use, and to type other features in "Other".
- If the tier is above the preset (for example the advanced tier for a mid preset), say so in the question. Example: "These features are above the preset 'mid'. Tick a feature to approve it for this project only."

A ticked candidate is **approved**. A candidate that is not ticked is **not approved**. Each feature that the user types in "Other" is **added by the user**. If an added feature is in the catalog, use its id. If not, give it a new id in the same format.

If a tier has no candidates, skip it. Tell the user in one line.

## 5. Tools

Get the tools for this language from `details.md` (section "Commands") and `code-style.md`: compiler, build tool, formatter, linter, test runner. Show them to the user in one list. Ask the user to tick the tools that you can use. Use the same checklist rules as in section 4.

## 6. Write the language file

Copy `kit:templates/language.md` to `<notes>/languages/<language>.md`. Fill it:
- **Catalog**, **Preset**, and **Source of preset**.
- **Tools:** the ticked tools, each with its command.
- **Approved features:** the approved ids, grouped by tier, each with its name.
- **Not approved:** the candidates that the user did not tick.
- **Added by the user:** the features from "Other".

Add the language file to `INDEX.md`.

In the drift check, do not replace the file. Add the new decisions to the sections, and add one line for each decision to "Changes", with the date.

## 7. Update the global defaults

Write the preset and the decisions of this walk-through to `~/.claude/contributor/defaults/<language>.md`. Use the same format as the language file, without the sections "Tools" and "Changes". If the file exists, replace each decision that this walk-through made, and keep the other decisions.

The defaults are only a template for the next project. Never copy a decision from the defaults into an existing project. Never copy a decision from a project into another project.

## Later: a feature that is not approved

During the work, you can need a feature that the language file does not approve. Stop before you use it. Ask the user:
- give the feature, the reason that you need it, and the alternative with approved features (with the cost of the alternative)
- options: **Approve for this project** or **Use the alternative**.

If the user approves it, add it to "Approved features", and add a line to "Changes". Do not change the global defaults.
