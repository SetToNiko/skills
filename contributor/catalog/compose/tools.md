# Compose tools

## Build

- `compose-bom` Compose BOM. Status: official. Use: gives matching versions to all Compose libraries from one BOM version. The library lines then have no version. Command: none. Config: `build.gradle.kts`, `gradle/libs.versions.toml`. Checks: none. Source: [Compose BOM](https://developer.android.com/develop/ui/compose/bom)
- `compose-compiler` Compose compiler plugin. Status: official. Use: compiles the @Composable functions. From Kotlin 2.0, it has the same version as the Kotlin compiler, and it is not part of the BOM. Command: none. Config: `build.gradle.kts`. Checks: none. Source: [Compose BOM](https://developer.android.com/develop/ui/compose/bom)
- `compose-baseline-profiles` Baseline Profiles with R8. Status: official. Use: better scroll and startup performance of Compose when the app is built with R8 and Baseline Profiles. Command: none. Config: none. Checks: none. Source: [Compose performance best practices](https://developer.android.com/develop/ui/compose/performance/bestpractices)

## Test

- `benchmarking` Benchmarking. Status: official. Use: measures the performance of the app. Command: none. Config: none. Checks: none. Source: [Benchmarking](https://developer.android.com/topic/performance/benchmarking/benchmarking-overview)

## Debug

- `inspect-performance` Performance inspection. Status: official. Use: finds performance problems of the app. Command: none. Config: none. Checks: none. Source: [Inspect Performance](https://developer.android.com/topic/performance/inspecting-overview)
