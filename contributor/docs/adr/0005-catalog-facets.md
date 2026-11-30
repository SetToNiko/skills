# Catalogs with facets, and framework catalogs

A catalog is a folder `catalog/<name>/` with one file for each facet: `features.md`, `style.md`, `organization.md`, `tools.md`, and `practices.md`, plus `INDEX.md`. An agent or a skill loads only the facet that it needs, for example only the style and the practices for a code review. Before, a catalog was one file with the features only.

The user selected this design on 2026-11-30, one decision at a time:

1. One folder for each catalog, with one file for each facet.
2. Five facets. Style is the form of the code. Practices are the methods of the maintainers.
3. A rule has an id, a level (`required` or `recommended`), a source link, and a check (`violation` with a regex, `tool` with a command, or `review`).
4. A tool has a status (`official`, `documented`, or `community`), and the ids of the rules that it checks.
5. Platforms and libraries with their own rules get framework catalogs, for example `android/` and `compose/`. The more specific source wins: the project notes, then the framework catalog, then the language catalog.
6. `INDEX.md` gives the kind, the application rule, the base, the version, and the sources. A newer minor version in a project updates the catalog without a question. A newer major version asks the user.
7. At most 25 rules with `Check: review` in each facet file. There is no limit on the mechanical rules.

## Considered Options

- One file with a section for each facet: simpler, but each reader loads all facets.
- Platform sections in the language catalog: fewer folders, but rules from different maintainers get mixed, and a project without the platform loads its rules.
- No limit on the size of a facet: the context has space, but a reviewer applies a long list of judgment rules less reliably. The limit of 25 is an estimate. The backlog has a test to measure it.

## Consequences

- `scripts/detect-features.sh` takes a catalog folder. Its `--check` also checks the rule and tool files.
- `scripts/check-rules.sh` runs the `violation` regexes on a project or on a diff. The review gets only the hits, and the `review` rules of the catalogs.
- Each `violation` regex must pass a test on a real project before it stays. A regex with mostly wrong hits becomes `review`. In the first pass, 5 of the Kotlin style regexes became `review` for this reason.
- The feature `compose` moved from the Kotlin catalog to the Compose catalog. The language files of older project notes still name `compose` as a Kotlin feature.
- A framework uses the knowledge level and the source of its base language. The walk-through asks no new question for it.
- Kotlin, Android, and Compose have all facets. The other 6 languages have only `features.md`. Discovery writes their other facets when a project needs them.
