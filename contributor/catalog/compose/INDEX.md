# Compose

- **Kind:** framework
- **Applies when:** a dependency `androidx.compose` is in a Gradle file or in `gradle/libs.versions.toml`
- **Builds on:** `kotlin`, `android`
- **Version:** Compose BOM 2026.09.00 (docs read on 2026-11-30)
- **Sources:** [Compose API guidelines](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md), [Compose component API guidelines](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md), [State and Jetpack Compose](https://developer.android.com/develop/ui/compose/state), [Compose performance best practices](https://developer.android.com/develop/ui/compose/performance/bestpractices), [Compose BOM](https://developer.android.com/develop/ui/compose/bom)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | Compose features in three tiers (composables, state, modifiers, lazy layouts, CompositionLocal), with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | Names of composables, the modifier parameter, the parameter order, slot APIs | You write UI code, or you review it |
| `organization.md` | State holders, stateful and stateless composables, one problem per component | You add screens or components |
| `tools.md` | Compose BOM, the Compose compiler, Baseline Profiles, performance tools | You set up or check the tools of a project |
| `practices.md` | State hoisting, remember, derived state, deferred reads, stability, lazy layouts | You write UI code, or you review it |

This catalog does not repeat the Kotlin or the Android rules. Read `kotlin/` and `android/` too.
