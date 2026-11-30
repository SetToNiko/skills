# Android tools

## Build

- `agp` Android Gradle Plugin. Status: official. Use: builds the app and its modules, and gives the `lint {}` block for the lint options. Command: none. Config: `build.gradle.kts` (module). Checks: none. Source: [Lint](https://developer.android.com/studio/write/lint#configure-lint-options-with-gradle)
- `hilt` Hilt. Status: official. Use: dependency injection for Android apps. Command: none. Config: `build.gradle.kts`. Checks: di-constructor, hilt-complex. Source: [App architecture](https://developer.android.com/topic/architecture#manage-dependencies-between-components)
- `r8` R8. Status: official. Use: shrinks, obfuscates, and optimizes the app. The page recommends the full mode. Command: none. Config: `proguard-rules.pro`. Checks: none. Source: [Recommendations for Android architecture, Performance](https://developer.android.com/topic/architecture/recommendations#performance)
- `baseline-profiles` Baseline Profiles and Startup Profiles. Status: official. Use: compile the critical code paths before the first start, for a shorter startup. Command: none. Config: none. Checks: none. Source: [Recommendations for Android architecture, Performance](https://developer.android.com/topic/architecture/recommendations#performance)

## Lint

- `android-lint` Android lint. Status: official. Use: finds problems of correctness, security, performance, usability, accessibility, and internationalization in the source files. Command: `./gradlew lint`. Config: `lint.xml` in the project root. Checks: none. Source: [Lint](https://developer.android.com/studio/write/lint)
- `lint-baseline` Lint baseline. Status: official. Use: records the current warnings, so that lint reports only the new problems. Command: `./gradlew lintDebug -Dlint.baselines.continue=true`. Config: `lint-baseline.xml`. Checks: none. Source: [Lint, Create a warnings baseline](https://developer.android.com/studio/write/lint#create-a-warnings-baseline)
- `android-studio-inspections` Android Studio inspections. Status: official. Use: runs lint and the IDE inspections while you edit, and through Code, Inspect Code. Command: none. Config: none. Checks: none. Source: [Lint, Run inspections manually](https://developer.android.com/studio/write/lint#run-inspections-manually)

## Test

- `macrobenchmark` Macrobenchmark. Status: official. Use: measures the startup and the UI rendering of the app, and finds performance regressions. Command: none. Config: none. Checks: none. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing)
