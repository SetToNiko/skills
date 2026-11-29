# Catalog import

Back to the file that sent you here.

Use this file when the project uses a language that has no catalog in `kit:catalog/`. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

## 1. Ask the user

Do not continue the onboarding before the user answers. Ask one question:

> The project uses <language>, and I have no catalog of its features. Do I write a catalog and add it to the skill?
> - **Yes, write a catalog**
> - **No, use tiers for this session only**

If the answer is "No", go to section 4.

## 2. Write the draft

1. Read `kit:catalog/FORMAT.md`. Use one existing catalog as an example of the size and the level of detail.
2. Find the official reference of the language (the language specification, the official book, or the official documentation). Use WebSearch or the `web-fetch` agent if they are available. Use the reference to find the features and their names. If you cannot get the reference, use your own knowledge, and tell the user.
3. Write the draft to `kit:catalog/<language>.md`. Give each feature a regex that finds it in a source line, or `Detect: none`.
4. Run `kit:scripts/detect-features.sh --check kit:catalog/<language>.md`. Correct each error. Run the check again until it gives "OK".
5. If the project has code in the language, run the detection on the project. Look at the first match of each feature. If a regex finds lines that are not the feature, make it more specific.

## 3. Show the draft

Show the user the features of each tier as a list of ids and names. Give the source of the draft in one line. Ask:
- **Save the catalog**
- **Change it** (the user gives the changes in "Other")
- **Do not save it** (go to section 4)

When the user selects "Save the catalog", the file stays in `kit:catalog/`. Tell the user that the catalog is now part of the skill. The skill folder is a git repository, so the user can commit the catalog.

## 4. Session-only tiers

If the user does not want a catalog, make the tiers in your context only. Use the same three tiers and the same rules as in `kit:catalog/FORMAT.md`, without the regexes. Do not write a catalog file.

The feature walk-through then has no detection for this language. It uses all the features of your tiers as candidates. In the language file, write "Catalog: session-only tiers".
