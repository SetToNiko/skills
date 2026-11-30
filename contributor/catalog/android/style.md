# Android style

These rules add to the Kotlin style (`kotlin/style.md`), or override it for Android code.

## Formatting

- `column-100` Code lines are at most 100 characters. Wrap the longer lines. Import and package lines are exempt. Level: required. Source: [Kotlin style guide, Line wrapping](https://developer.android.com/kotlin/style-guide#line-wrapping). Check: violation `^[ \t].{100,}$`
- `braces-required` Use braces for the bodies of `if`, `for`, `when` branches, `do`, and `while`. A one-line `if` with at most one `else` is the exception. Level: required. Source: [Kotlin style guide, Braces](https://developer.android.com/kotlin/style-guide#braces). Check: review
- `empty-catch` An empty `catch` block uses K&R style, with the closing brace on its own line. Level: required. Source: [Kotlin style guide, Empty blocks](https://developer.android.com/kotlin/style-guide#empty-blocks). Check: violation `catch \(.*\) \{\}`
- `space-before-brace` Put a space before each opening curly brace. Level: required. Source: [Kotlin style guide, Whitespace](https://developer.android.com/kotlin/style-guide#horizontal). Check: violation `[)\w]\{`
- `else-space` Put a space between a closing brace and a following `else` or `catch`. Level: required. Source: [Kotlin style guide, Whitespace](https://developer.android.com/kotlin/style-guide#horizontal). Check: violation `\}(else|catch)`
- `comment-space-both` An end-of-line `//` comment has a space on both sides of the `//`. Level: required. Source: [Kotlin style guide, Whitespace](https://developer.android.com/kotlin/style-guide#horizontal). Check: violation `[^\s:/"]//`
- `params-own-line` When a function signature does not fit on one line, put each parameter declaration on its own line. Level: required. Source: [Kotlin style guide, Functions](https://developer.android.com/kotlin/style-guide#line-wrapping). Check: review
- `wrap-operator` When a line breaks at an operator, the break comes after the operator. Level: required. Source: [Kotlin style guide, Where to break](https://developer.android.com/kotlin/style-guide#line-wrapping). Check: review
- `wrap-high-level` Put line breaks at a higher syntactic level when possible. Level: recommended. Source: [Kotlin style guide, Where to break](https://developer.android.com/kotlin/style-guide#line-wrapping). Check: review
- `blank-between-members` Put a single blank line between consecutive class members, except between consecutive properties. Level: required. Source: [Kotlin style guide, Vertical](https://developer.android.com/kotlin/style-guide#vertical). Check: review

## Naming

- `constant-upper` Constant names use UPPER_SNAKE_CASE. Level: required. Source: [Kotlin style guide, Constant names](https://developer.android.com/kotlin/style-guide#constant-names). Overrides: kotlin/name-const-screaming. Check: violation `const val [a-z]`
- `const-scope` Define constant values only inside an `object` or at the top level. Level: required. Source: [Kotlin style guide, Constant names](https://developer.android.com/kotlin/style-guide#constant-names). Check: review
- `no-name-prefix` Do not use prefixes or suffixes such as `m`, `s`, `k`, or a trailing underscore, except for backing properties. Level: required. Source: [Kotlin style guide, Naming](https://developer.android.com/kotlin/style-guide#naming). Check: violation `(val|var) ((m|s|k)[A-Z]|[a-z]\w*_\b)`
- `no-space-names` Function names do not contain spaces. Level: recommended. Source: [Kotlin style guide, Function names](https://developer.android.com/kotlin/style-guide#function-names). Check: violation `fun \x60[^\x60]*\s[^\x60]*\x60`
- `camel-acronyms` Write acronyms in lowercase after the first letter inside camelCase names: `XmlHttpRequest`, not `XMLHTTPRequest`. Level: required. Source: [Kotlin style guide, Camel case](https://developer.android.com/kotlin/style-guide#camel-case). Overrides: kotlin/name-acronym. Check: review
- `test-name` A test class has the name of the class that it tests, with the suffix `Test`. Level: required. Source: [Kotlin style guide, Type names](https://developer.android.com/kotlin/style-guide#type-names). Check: review

## Documentation

- `kdoc-public` Every public type, and every public or protected member of such a type, has KDoc, with the exceptions that the page lists. Level: required. Source: [Kotlin style guide, Usage](https://developer.android.com/kotlin/style-guide#usage). Overrides: kotlin/kdoc-public-api. Check: review
- `kdoc-summary` Each KDoc block starts with a short summary fragment: a noun or verb phrase, capitalized and punctuated. Level: required. Source: [Kotlin style guide, Summary fragment](https://developer.android.com/kotlin/style-guide#summary-fragment). Check: review
- `kdoc-tags` Block tags come in the order `@constructor`, `@receiver`, `@param`, `@property`, `@return`, `@throws`, `@see`, and never have an empty description. Level: required. Source: [Kotlin style guide, Block tags](https://developer.android.com/kotlin/style-guide#block-tags). Check: review
