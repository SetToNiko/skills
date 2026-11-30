# Catalog format

A catalog describes one language or one framework, as its creators and maintainers document it. It has five facets, one file for each facet. An agent or a skill loads only the facet that it needs. Example: a code review loads `style.md` and `practices.md`.

The catalog is general. The knowledge and the decisions of one project are in the project notes, not in the catalog.

## Folder

`kit:catalog/<name>/`. The name is in lowercase, without spaces. Examples: `kotlin/`, `rust/`, `android/`, `compose/`.

| File | Contents |
|---|---|
| `INDEX.md` | Kind, application rule, base, version, sources, and the table of the facet files |
| `features.md` | The features in three tiers, with Detect regexes. `scripts/detect-features.sh` reads it. |
| `style.md` | The form of the code: naming, formatting, whitespace, comments, and doc comments |
| `organization.md` | Source files, file names, packages, modules, layers, and the order of declarations |
| `tools.md` | The toolchain: build, format, lint, test, docs, and debug tools |
| `practices.md` | The methods of the maintainers: idioms, error handling, state, architecture, tests, performance |

A facet file can be missing. Then the catalog has no content for that facet yet. Discovery writes it when a project needs it (`kit:workflow/catalog-import.md`).

## Languages and frameworks

- **Language catalog:** only the content of the language maintainers. Example: `kotlin/` has the content of JetBrains.
- **Framework catalog:** a platform or a library with its own documented rules. Example: `android/` and `compose/` have the content of Google.
- A project uses the catalogs of its languages and of its frameworks together. If two sources disagree, the more specific source wins. The order is the project notes, then the framework catalog, then the language catalog.
- A framework catalog does not repeat the rules of its language. It keeps only its own rules and the rules where it differs. A rule that changes a rule of the language says so: `Overrides: <language>/<rule id>`.

## INDEX.md

```md
# Compose

- **Kind:** framework
- **Applies when:** the dependency `androidx.compose` is in a Gradle file
- **Builds on:** `kotlin`
- **Version:** Compose BOM 2026.09.00 (docs read on 2026-11-30)
- **Sources:** [Compose API guidelines](https://...), [State and Jetpack Compose](https://...)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | ... | The walk-through, the drift check, the review |
```

- **Kind:** `language` or `framework`.
- **Applies when:** for a language, the file globs. For a framework, the signal in the manifests: a dependency, a plugin, or a file.
- **Builds on:** for a framework, the catalogs that it extends. For a language, `none`.
- **Version:** the version that the docs describe, and the date of the read. Discovery compares it with the version of the project (`kit:workflow/catalog-import.md`, section "Age").
- **Sources:** the official pages that the facets come from.

## features.md

```md
# Kotlin features

## Files

`*.kt`, `*.kts`

## Exclude

`*.gradle.kts`, `Example*Test.kt`

## Basic

- `fun` Functions. Detect: `\bfun\s+\w+`

## Intermediate

- `data-class` Data classes. Detect: `\bdata\s+class\b`

## Advanced

- `variance` Variance and subtyping rules. Detect: none
```

- **Files:** one line with one or more globs in backticks, separated by a comma and a space. The detection reads only these files.
- **Exclude** (optional): one line with globs of file names in backticks. A glob has no slash. The detection does not read these files. List build scripts and the files that a project template or a generator writes. The detection ignores the files in `.gitignore`, so do not list them.
- **Tiers:** the sections `## Basic`, `## Intermediate`, and `## Advanced`, in this order.
- **Feature line:** `- `<id>` <Name>. Detect: `<regex>``
  - `<id>`: lowercase letters, digits, and hyphens. It is unique in the catalog. The language files of the projects use it.
  - `<Name>`: a short name, then a period.
  - `<regex>`: a ripgrep regular expression (Rust regex syntax: no look-around, no back-references). It finds a use of the feature in one source line. Write `\x60` for a backtick. Write `Detect: none` if a regex cannot find the feature.
- **Tier of a feature:**
  - **Basic:** each developer of the language knows it in the first weeks. The walk-through approves these features without a question.
  - **Intermediate:** a developer with one or two years of the language knows it.
  - **Advanced:** a specialist knows it, or it has a high risk of misuse.
- **Size:** 8 to 15 features in each tier for a language. A framework can have fewer. Give one feature for each concept, not for each syntax variant.

## Rules: style.md, organization.md, practices.md

Group the rules under `## <topic>` headings. Each rule is one line:

```md
- `<id>` <Rule>. Level: <level>. Source: [<page>, <section>](<URL>). Check: <check>
```

- `<id>`: lowercase letters, digits, and hyphens. It is unique in the catalog. Review findings and project notes refer to it as `<catalog>/<id>`, for example `kotlin/naming-types`.
- `<Rule>`: one sentence, as the source says it.
- **Level:**
  - `required`: the source says must, always, or never, or the official formatter enforces the rule.
  - `recommended`: the source says prefer, should, consider, or avoid.
- **Source:** a link to the section of the official page, with its anchor.
- **Check:** how an agent verifies the rule. It is always the last field of the line.
  - `violation `<regex>``: the regex matches a source line that breaks the rule. Use it only when one line shows the break reliably. `scripts/check-rules.sh` runs these regexes.
  - `tool `<command>``: an official tool checks the rule. The id of the tool is in `tools.md`.
  - `review`: only a reviewer can judge the rule.
- **Overrides** (optional, framework catalogs only): add ` Overrides: <catalog>/<id>.` before `Check:` when the rule replaces a rule of the language.
- **Size:** at most 25 rules with `Check: review` in each file. Keep the rules that matter most for a code review. There is no limit on the `violation` and `tool` rules, because a script runs them.

A `violation` regex must be specific. Before you keep one, run `scripts/check-rules.sh` on a real project. If most hits are correct code, change the check to `review`.

## Tools: tools.md

Group the tools under `## <use>` headings: `Build`, `Format`, `Lint`, `Test`, `Docs`, `Debug`. Each tool is one line:

```md
- `<id>` <Name>. Status: <status>. Use: <uses>. Command: `<command>` or none. Config: `<file>` or none. Checks: <rule ids> or none. Source: [<title>](<URL>)
```

- **Status:**
  - `official`: the language or framework maintainers make the tool.
  - `documented`: the official docs recommend it, but other people make it.
  - `community`: wide use, but the official docs do not name it.
- **Checks:** the ids of the rules that the tool checks. A review can run the tool in place of a manual check of these rules.

The project notes approve the tools that a project uses (`kit:workflow/feature-walkthrough.md`, section 6). The catalog only says which tools exist and who makes them.

## Check a catalog

Run `kit:scripts/detect-features.sh --check <catalog folder>`. It parses each line of each facet file, and compiles each regex. It also checks that each id is unique, and that each file has at most 25 `review` rules. It gives each error with its file and line number.
