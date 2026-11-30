# Catalog import

Back to the file that sent you here.

Use this file when the project uses a language that has no catalog in `kit:catalog/`. Do it without a question to the user. The summary of the onboarding tells the user about the new catalog.

A catalog is a general source about the language, for all projects. It comes from the creators and the maintainers of the language. The knowledge of the contributor in one project is not in the catalog. It is in the language file of the project notes.

## 1. Write the draft

1. Read `kit:catalog/FORMAT.md`. Use one existing catalog as an example of the size and the level of detail.
2. Find the official reference of the language (the language specification, the official book, or the official documentation). Use WebSearch or the `web-fetch` agent. Use the reference to find the features and their names.
3. If you cannot get the reference, use your own knowledge. Write the line `Source: model knowledge, not checked against the official reference` at the top of the catalog. Add the gap to the summary.
4. Write the draft to `kit:catalog/<language>.md`. Give each feature a regex that finds it in a source line, or `Detect: none`.

## 2. Check the draft

1. Run `kit:scripts/detect-features.sh --check kit:catalog/<language>.md`. Correct each error. Run the check again until it gives "OK".
2. If the project has code in the language, run the detection on the project. Look at the first match of each feature. If a regex finds lines that are not the feature, make it more specific.

The catalog stays in `kit:catalog/`. The skill folder is a git repository. The summary tells the user to commit the new catalog.

## 3. If the check fails

If the check of section 2 still fails after 3 corrections, delete the draft. Make the tiers in your context only. Use the same three tiers and the same rules as in `kit:catalog/FORMAT.md`, without the regexes. The feature walk-through then has no detection for this language. It uses all the features of your tiers as candidates. In the language file, write "Catalog: session-only tiers". Add the gap to the summary.
