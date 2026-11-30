# Kotlin tools

## Build

- `kotlin-gradle-plugin` Kotlin Gradle plugin. Status: official. Use: adds Kotlin to a Gradle build, for example `kotlin("jvm") version "2.4.21"` in the Kotlin DSL. Command: none. Config: `build.gradle.kts`. Checks: none. Source: [Gradle](https://kotlinlang.org/docs/gradle.html)
- `gradle-kotlin-dsl` Gradle Kotlin DSL. Status: documented. Use: writes Gradle build scripts in Kotlin. Command: none. Config: `build.gradle.kts`. Checks: none. Source: [Gradle](https://kotlinlang.org/docs/gradle.html)
- `kotlin-maven-plugin` Kotlin Maven plugin. Status: official. Use: adds Kotlin to a Maven build, with the version in `pom.xml`. Command: none. Config: `pom.xml`. Checks: none. Source: [Kotlin release process](https://kotlinlang.org/docs/releases.html)
- `ksp` Kotlin Symbol Processing (KSP). Status: official. Use: annotation processing for Kotlin. Command: none. Config: `build.gradle.kts`. Checks: none. Source: [Gradle](https://kotlinlang.org/docs/gradle.html)

## Format

- `intellij-kotlin-style` IntelliJ IDEA Kotlin code style. Status: official. Use: formats the code with the Kotlin style guide (Settings, Editor, Code Style, Kotlin, "Set from", Kotlin style guide). Command: none. Config: `kotlin.code.style=official` in `gradle.properties`. Checks: indent-spaces, binary-operator-spaces, no-space-inside-brackets, no-space-around-dot, space-after-control-keyword, no-space-before-call-paren, else-catch-same-line, semicolons, trailing-comma-declaration. Source: [Coding conventions](https://kotlinlang.org/docs/coding-conventions.html)
- `android-studio-style` Android Studio with the Kotlin code style. Status: documented. Use: the same code style settings as IntelliJ IDEA. Command: none. Config: `kotlin.code.style=official` in `gradle.properties`. Checks: indent-spaces, binary-operator-spaces, no-space-inside-brackets, no-space-around-dot, space-after-control-keyword, no-space-before-call-paren, else-catch-same-line, semicolons, trailing-comma-declaration. Source: [Coding conventions](https://kotlinlang.org/docs/coding-conventions.html)

## Lint

- `intellij-inspections` IntelliJ IDEA inspections for formatting and naming. Status: official. Use: shows formatting problems (turn on "Incorrect formatting" in Settings, Editor, Inspections, General). The naming inspections are on by default. Command: none. Config: none. Checks: name-class-upper-camel, name-function-camel, name-const-screaming, name-backing-underscore, indent-spaces, binary-operator-spaces, no-space-inside-brackets. Source: [Coding conventions](https://kotlinlang.org/docs/coding-conventions.html)

## Docs

- `dokka` Dokka. Status: official. Use: makes documentation from KDoc in several formats, also Javadoc. Command: none. Config: `build.gradle.kts`. Checks: none. Source: [Document Kotlin code: KDoc](https://kotlinlang.org/docs/kotlin-doc.html)
