# Catalog import

Back to the file that sent you here.

Use this file in these cases. Do it without a question to the user, except for a major version (section 4). The summary of the onboarding tells the user about each change.
- The project uses a language or a framework that has no catalog in `kit:catalog/`.
- A catalog of the project has no file for a facet (`style.md`, `organization.md`, `tools.md`, or `practices.md`).
- The project uses a newer version than the catalog (section 4).

A catalog is a general source about a language or a framework, for all projects. It comes from the creators and the maintainers. The knowledge of the contributor in one project is not in the catalog. It is in the language files of the project notes. The format is in `kit:catalog/FORMAT.md`.

## 1. Find the catalogs of the project

1. **Languages:** the file extensions of `git ls-files`. Compare them with the line "Applies when" of each `kit:catalog/*/INDEX.md` with the kind `language`.
2. **Frameworks:** the manifests (for example `build.gradle.kts`, `gradle/libs.versions.toml`, `package.json`, `Cargo.toml`, `pyproject.toml`). Compare them with the line "Applies when" of each `kit:catalog/*/INDEX.md` with the kind `framework`.
3. A framework that the manifests show, with documented rules of its own, and with no catalog, is a new catalog. Examples: Android, Compose, React, Django. A small library with no style guide or architecture guide of its own is not a framework catalog.

## 2. Write the catalog

For a new catalog, or for each missing facet file:
1. Read `kit:catalog/FORMAT.md`. Use `kit:catalog/kotlin/` as an example of the size and the level of detail.
2. Find the official pages of the maintainers. Examples: the language reference, the style guide or coding conventions, the architecture guides, and the tool docs. Use the `web-fetch` agent or WebSearch. Start one `web-fetch` agent for each catalog, in the background, and give it the format of the facets. Show the progress (`kit:SKILL.md`, section 1, "Progress").
3. Write only the rules that the pages state. Give each rule its source link with the anchor of its section.
4. A framework catalog does not repeat the rules of its language. Keep only its own rules, and mark each rule that replaces a rule of the language with `Overrides:`.
5. If you cannot get the official pages, use your own knowledge. Write the line `Source: model knowledge, not checked against the official docs` in `INDEX.md`. Add the gap to the summary.
6. Write `INDEX.md` with the version of the docs and the date of the read.

## 3. Check the catalog

1. Run `kit:scripts/detect-features.sh --check kit:catalog/<name>`. Correct each error. Run the check again until it gives "OK".
2. Run the detection on the project (`kit:scripts/detect-features.sh kit:catalog/<name> <root>`). Look at the first match of each feature. If a regex finds lines that are not the feature, make it more specific.
3. Run `kit:scripts/check-rules.sh kit:catalog/<name> <root>`. Look at the hits of each `violation` rule. If most hits are correct code, change the check of the rule to `review`.
4. Test each `violation` regex with one line that breaks its rule. A regex that does not match it is dead. Correct it, or change the check to `review`.
5. Read each rule next to its source section. Copy each exception of the source into the rule (for example "Exception: a property that refers to a singleton object"). A rule without its exceptions gives wrong findings in each project.

The catalog stays in `kit:catalog/`. The skill folder is a git repository. The summary tells the user to commit the new or changed catalog.

If the check of step 1 still fails after 3 corrections for `features.md`, delete the draft of `features.md`. Make the tiers in your context only. Use the same three tiers and the same rules as in `kit:catalog/FORMAT.md`, without the regexes. The feature walk-through then has no detection for this catalog. It uses all the features of your tiers as candidates. In the language file, write "Catalog: session-only tiers". Add the gap to the summary.

## 4. Age

Compare the version of the project with the field "Version" of the `INDEX.md` of each catalog. Get the version of the project from its manifests, for example `kotlin = "2.3.21"` or `composeBom = "2026.09.00"` in `gradle/libs.versions.toml`.

- **The same version, or an older one:** no change.
- **A newer minor version** (for example 2.4 to 2.5): update the catalog without a question. Read the official pages again, and do sections 2 and 3 for the changed rules and features. Write the new version and the date into `INDEX.md`. The summary names the changes.
- **A newer major version** (for example 2.x to 3.0): ask the user before the update. A major version can delete or change many rules, and all projects use the catalog.
- **"Version" is "not checked" or gives no version:** tell the user in the summary. Do not update.
