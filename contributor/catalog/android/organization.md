# Android organization

These rules add to the Kotlin organization (`kotlin/organization.md`) for Android apps.

## Source files

- `utf8` Encode all source files as UTF-8. Level: required. Source: [Kotlin style guide, Source files](https://developer.android.com/kotlin/style-guide#source-files). Check: review
- `file-order` A `.kt` file has, in this order: an optional header, the file annotations, the package statement, the import statements, and the top-level declarations. Level: required. Source: [Kotlin style guide, Structure](https://developer.android.com/kotlin/style-guide#structure). Check: review
- `section-blank` Exactly one blank line separates these sections of a file. Level: required. Source: [Kotlin style guide, Structure](https://developer.android.com/kotlin/style-guide#structure). Check: review
- `license-header` A copyright or license header is at the top of the file, in a multi-line `/* */` comment, not in a KDoc or a `//` comment. Level: required. Source: [Kotlin style guide, Copyright / License](https://developer.android.com/kotlin/style-guide#copyright-license). Check: review
- `file-focus` A file has one theme, and as few public declarations as possible. Level: recommended. Source: [Kotlin style guide, Top-level declarations](https://developer.android.com/kotlin/style-guide#top-level-declarations). Check: review
- `file-logical-order` The declarations have a logical order that the maintainer can explain, not the order in which they were added. Level: recommended. Source: [Kotlin style guide, Top-level declarations](https://developer.android.com/kotlin/style-guide#top-level-declarations). Check: review
- `imports-no-wildcard` Do not use wildcard imports. Level: required. Source: [Kotlin style guide, Import statements](https://developer.android.com/kotlin/style-guide#import-statements). Check: violation `^import .*\*$`
- `imports-sorted` The import statements are one list, sorted in ASCII order, and never wrapped. Level: required. Source: [Kotlin style guide, Import statements](https://developer.android.com/kotlin/style-guide#import-statements). Check: review

## Layers

- `two-layers` Design each app with at least two layers: a UI layer and a data layer. Level: recommended. Source: [App architecture, Recommended app architecture](https://developer.android.com/topic/architecture#recommended-app-arch). Check: review
- `domain-when-needed` Add a domain layer only when it is necessary, for example for complex business logic, or for logic that several ViewModels use. Level: recommended. Source: [App architecture, Domain layer](https://developer.android.com/topic/architecture#domain-layer). Check: review
- `dependency-direction` The UI layer depends on the domain or the data layer, and the domain layer depends on the data layer. Level: recommended. Source: [App architecture, Recommended app architecture](https://developer.android.com/topic/architecture#recommended-app-arch). Check: review

## Modules

- `modularize-when-needed` Use modules when you need reuse, strict visibility control, or Play Feature Delivery. Level: recommended. Source: [Modularization, Is modularization the right technique for me?](https://developer.android.com/topic/modularization#is-modularization-the-right-technique-for-me). Check: review
- `module-boundaries` Give each module a clear responsibility, with clear boundaries. Level: recommended. Source: [App architecture, General best practices](https://developer.android.com/topic/architecture#general-best-practices). Check: review
- `expose-little` Expose as little as possible from each module, and do not make shortcuts that expose implementation details. Level: recommended. Source: [App architecture, General best practices](https://developer.android.com/topic/architecture#general-best-practices). Check: review
- `module-granularity` Select a module size with care: too many small modules add overhead, and too few modules lose the benefits. Level: recommended. Source: [Modularization, Common pitfalls](https://developer.android.com/topic/modularization#common-pitfalls). Check: review
