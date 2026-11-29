# Catalog format

A catalog lists the features of one language in three tiers. The contributor uses it for the feature walk-through and for the drift check. `kit:scripts/detect-features.sh` reads it.

## File name

`kit:catalog/<language>.md`. The language name is in lowercase, without spaces. Examples: `rust.md`, `typescript.md`, `python.md`.

## Structure

```md
# <Language>

## Files

`*.rs`

## Exclude

`build.rs`

## Basic

- `fn` Functions. Detect: `\bfn\s+\w+`

## Intermediate

- `trait-def` Trait definitions. Detect: `\btrait\s+\w+`

## Advanced

- `unsafe` Unsafe blocks and functions. Detect: `\bunsafe\b`
- `variance` Variance and subtyping rules. Detect: none
```

## Rules

- **Files:** one line with one or more globs in backticks, separated by a comma and a space. The detection reads only these files.
- **Exclude** (optional): one line with globs of file names in backticks, separated by a comma and a space. A glob has no slash. The detection does not read these files. List build scripts and the files that a project template or a generator writes. Example: `*.gradle.kts`, `Example*Test.kt` for Kotlin. The detection ignores the files in `.gitignore` (for example `build/`), so do not list them.
- **Tiers:** the sections `## Basic`, `## Intermediate`, and `## Advanced`, in this order.
- **Feature line:** `- `<id>` <Name>. Detect: `<regex>``
  - `<id>`: lowercase letters, digits, and hyphens. It is unique in the catalog. The language files use it.
  - `<Name>`: a short name, then a period.
  - `<regex>`: a ripgrep regular expression (Rust regex syntax: no look-around, no back-references). The regex finds the feature in a source line. Write `\x60` for a backtick, because the regex is in backticks. Write `Detect: none` if a regex cannot find the feature.
- **Tier of a feature:**
  - **Basic:** each developer of the language knows it in the first weeks. The walk-through approves these features without a question.
  - **Intermediate:** a developer with one or two years of the language knows it.
  - **Advanced:** a specialist knows it, or it has a high risk of misuse.
- **Size:** 8 to 15 features in each tier. Give one feature for each concept, not for each syntax variant.
- **False positives:** a regex can match a comment or a string. That is acceptable, because the user sees each detected feature before approval. Make the regex specific enough that a typical file does not match it by accident.

## Check a catalog

Run `kit:scripts/detect-features.sh --check <catalog>`. It parses each line and compiles each regex. It gives each error with its line number.
