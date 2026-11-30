# Android

- **Kind:** framework
- **Applies when:** the plugin `com.android.application` or `com.android.library` is in a Gradle file
- **Builds on:** `kotlin`
- **Version:** the pages give no version (docs read on 2026-11-30). Compare the version of the Android Gradle Plugin of the project (`agp` in the version catalog) by hand.
- **Sources:** [Kotlin style guide](https://developer.android.com/kotlin/style-guide), [App architecture](https://developer.android.com/topic/architecture), [Recommendations for Android architecture](https://developer.android.com/topic/architecture/recommendations), [Modularization](https://developer.android.com/topic/modularization), [Lint](https://developer.android.com/studio/write/lint)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | Android features in three tiers (activities, ViewModel, Room, Navigation, Hilt), with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | The Android differences to the Kotlin style: line length, braces, naming, KDoc | You write code, or you review code |
| `organization.md` | Source file structure, imports, layers, modules | You add files, or you review the structure |
| `tools.md` | Android Gradle Plugin, Hilt, R8, Android lint, Macrobenchmark | You set up or check the tools of a project |
| `practices.md` | Layers, unidirectional data flow, ViewModel, lifecycle, dependency injection, tests | You write code, or you review code |

This catalog does not repeat the Kotlin rules. Read `kotlin/` too. The rules with `Overrides:` replace a Kotlin rule for Android code. The Compose UI rules are in `compose/`.
