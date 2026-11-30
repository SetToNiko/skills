# Kotlin style

## Indentation

- `indent-spaces` Use four spaces for indentation and do not use tabs. Level: required. Source: [Coding conventions, Indentation](https://kotlinlang.org/docs/coding-conventions.html#indentation). Check: violation `^[ \t]*\t`
- `brace-placement` Put the opening brace at the end of the first line, and the closing brace on its own line, aligned with the construct. Level: required. Source: [Coding conventions, Indentation](https://kotlinlang.org/docs/coding-conventions.html#indentation). Check: review

## Whitespace

- `binary-operator-spaces` Put spaces around binary operators, except around the range operator `..`. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: review
- `no-space-inside-brackets` Never put a space after `(` or `[`, or before `]` or `)`. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `[(\[][ \t]+[^ \t]|[^ \t][ \t]+[\])]`
- `no-space-around-dot` Never put a space around `.` or `?.`. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `[A-Za-z0-9_)\]][ \t]+\??\.[A-Za-z_]`
- `no-space-around-colon-colon` Do not put spaces around `::`. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `[ \t]::|::[ \t]`
- `nullable-no-space` Do not put a space before the `?` that marks a nullable type. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `[A-Za-z0-9_>] \?([ ,)>=]|$)`
- `space-after-control-keyword` Put a space between `if`, `when`, `for`, or `while` and the opening parenthesis. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `\b(if|when|for|while)\(`
- `no-space-before-call-paren` Do not put a space before the opening parenthesis in a primary constructor declaration, method declaration, or method call. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `\b(fun|class) [A-Za-z_]\w* \(`
- `colon-declaration` Do not put a space before `:` when it separates a declaration and its type. Level: required. Source: [Coding conventions, Colon](https://kotlinlang.org/docs/coding-conventions.html#colon). Check: violation `\b(val|var) [A-Za-z_]\w* :|\bfun [^(]*\([^)]*\) :|[(,] ?[A-Za-z_]\w* :`
- `colon-supertype` Put a space before `:` when it separates a type and a supertype, when it delegates to a constructor, and after the `object` keyword. Level: required. Source: [Coding conventions, Colon](https://kotlinlang.org/docs/coding-conventions.html#colon). Check: violation `\bobject:|\bclass [A-Za-z_]\w*(<[^>]*>)?(\([^)]*\))?: `
- `space-after-colon` Always put a space after `:`. Level: required. Source: [Coding conventions, Colon](https://kotlinlang.org/docs/coding-conventions.html#colon). Check: review
- `comment-space` Put a space after `//`. Level: required. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: violation `(^|[ \t])//[^ /\t]`
- `no-horizontal-alignment` Avoid horizontal alignment of any kind. Level: recommended. Source: [Coding conventions, Horizontal whitespace](https://kotlinlang.org/docs/coding-conventions.html#horizontal-whitespace). Check: review
- `named-argument-spacing` Put spaces around the `=` sign that separates an argument name from its value. Level: required. Source: [Coding conventions, Method calls](https://kotlinlang.org/docs/coding-conventions.html#method-calls). Check: review

## Line breaks and wrapping

- `if-multiline-condition` If the condition of an `if` or `when` is multiline, always use curly braces around the body, and indent each following condition line by four spaces. Level: required. Source: [Coding conventions, Control flow statements](https://kotlinlang.org/docs/coding-conventions.html#control-flow-statements). Check: review
- `else-catch-same-line` Put `else`, `catch`, `finally`, and the `while` of a `do-while` on the same line as the preceding curly brace. Level: required. Source: [Coding conventions, Control flow statements](https://kotlinlang.org/docs/coding-conventions.html#control-flow-statements). Check: violation `^[ \t]*(else \{|else if \(|catch \(|finally \{)`
- `short-when-branch` Put short `when` branches on the same line as the condition, without braces. Level: required. Source: [Coding conventions, Control flow statements](https://kotlinlang.org/docs/coding-conventions.html#control-flow-statements). Check: review
- `argument-list-breaks` In long argument lists, put a line break after the opening parenthesis and indent the arguments by four spaces. Level: required. Source: [Coding conventions, Method calls](https://kotlinlang.org/docs/coding-conventions.html#method-calls). Check: review
- `lambda-params-linebreak` In a multiline lambda, put the parameter names on the first line, followed by the arrow and the newline. Level: required. Source: [Coding conventions, Lambdas](https://kotlinlang.org/docs/coding-conventions.html#lambdas). Check: review
- `chained-call-dot` When you wrap a chained call, put the `.` or `?.` at the start of the next line, with a single indent. Level: required. Source: [Coding conventions, Wrap chained calls](https://kotlinlang.org/docs/coding-conventions.html#wrap-chained-calls). Check: violation `^[ \t]*[^ \t*/][^/]*[A-Za-z0-9_)\]]\??\.[ \t]*$`
- `class-header-long` For a long class header, put each primary constructor parameter on its own indented line, with the closing parenthesis on a new line. Level: recommended. Source: [Coding conventions, Class headers](https://kotlinlang.org/docs/coding-conventions.html#class-headers). Check: review
- `trailing-comma-declaration` Use trailing commas at the declaration site. Level: recommended. Source: [Coding conventions, Trailing commas](https://kotlinlang.org/docs/coding-conventions.html#trailing-commas). Check: review
- `lambda-spacing` Use spaces around the curly braces and the arrow in lambdas. Level: recommended. Source: [Coding conventions, Lambdas](https://kotlinlang.org/docs/coding-conventions.html#lambdas). Check: review
- `lambda-outside-parens` If a call takes a single lambda, pass the lambda outside the parentheses whenever possible. Level: recommended. Source: [Coding conventions, Lambdas](https://kotlinlang.org/docs/coding-conventions.html#lambdas). Check: violation `\(\{`
- `lambda-label-space` Do not put a space between a lambda label and its opening curly brace. Level: required. Source: [Coding conventions, Lambdas](https://kotlinlang.org/docs/coding-conventions.html#lambdas). Check: violation `@ +\{`
- `property-accessors` For more complex properties, always put `get` and `set` on separate lines. Level: required. Source: [Coding conventions, Properties](https://kotlinlang.org/docs/coding-conventions.html#properties). Check: review

## Modifiers and annotations

- `modifier-order` Put modifiers in the order that the page gives, starting with `public`, `protected`, `private`, or `internal`. Level: required. Source: [Coding conventions, Modifiers order](https://kotlinlang.org/docs/coding-conventions.html#modifiers-order). Check: violation `\b(final|open|abstract|sealed|const|external|override|lateinit|tailrec|vararg|suspend|inner|enum|annotation|companion|inline|value|infix|operator|data|expect|actual)\s+(public|protected|private|internal)\b`
- `annotations-before-modifiers` Place all annotations before modifiers. Level: required. Source: [Coding conventions, Modifiers order](https://kotlinlang.org/docs/coding-conventions.html#modifiers-order). Check: violation `\b(public|protected|private|internal|override|open|abstract|final|data|const|lateinit|suspend|inline|operator|infix|companion|inner|enum|sealed|external|tailrec|vararg|value|expect|actual)\s+@[A-Za-z]`
- `annotations-own-line` Place annotations on separate lines before the declaration, with the same indentation. Annotations without arguments can share the line. Level: required. Source: [Coding conventions, Annotations](https://kotlinlang.org/docs/coding-conventions.html#annotations). Check: review
- `redundant-modifiers` Unless you work on a library, omit redundant modifiers such as `public`. Level: required. Source: [Coding conventions, Modifiers order](https://kotlinlang.org/docs/coding-conventions.html#modifiers-order). Check: review

## Naming

- `name-class-upper-camel` Names of classes and objects use upper camel case. Level: required. Source: [Coding conventions, Naming rules](https://kotlinlang.org/docs/coding-conventions.html#naming-rules). Check: violation `\b(class|object|interface) [a-z]`
- `name-function-camel` Names of functions, properties, and local variables start with a lowercase letter, use camel case, and do not use underscores. Exception: a property that refers to a singleton object can use the style of an object declaration (for example `val Typography`). Level: required. Source: [Coding conventions, Function names](https://kotlinlang.org/docs/coding-conventions.html#function-names). Check: review
- `name-const-screaming` Name constants in all uppercase with underscores between words, such as `MAX_COUNT`. Level: recommended. Source: [Coding conventions, Property names](https://kotlinlang.org/docs/coding-conventions.html#property-names). Check: violation `\bconst val [a-z]`
- `name-acronym` For acronyms longer than two letters, capitalize only the first letter, as in `HttpInputStream`. For two-letter acronyms, use uppercase for both letters, as in `IOStream`. Level: required. Source: [Coding conventions, Choose good names](https://kotlinlang.org/docs/coding-conventions.html#choose-good-names). Check: review
- `name-meaningless` Avoid meaningless words such as `Manager` and `Wrapper` in names. Level: recommended. Source: [Coding conventions, Choose good names](https://kotlinlang.org/docs/coding-conventions.html#choose-good-names). Check: violation `\b(class|object|interface|fun|val|var) \w*(Manager|Wrapper)\b`
- `name-method-verb` Name methods with a verb phrase that shows whether they change the object or return a new one, such as `sort` and `sorted`. Level: recommended. Source: [Coding conventions, Choose good names](https://kotlinlang.org/docs/coding-conventions.html#choose-good-names). Check: review
- `name-backing-underscore` When a private property and a non-private property represent the same concept, use an underscore prefix for the private property name. Level: required. Source: [Coding conventions, Names for backing properties](https://kotlinlang.org/docs/coding-conventions.html#names-for-backing-properties). Check: review
- `name-test-backticks` Use method names with spaces in backticks only in tests. Level: recommended. Source: [Coding conventions, Names for test methods](https://kotlinlang.org/docs/coding-conventions.html#names-for-test-methods). Check: review

## Comments and KDoc

- `kdoc-multiline-format` For a longer doc comment, put the opening `/**` on its own line, and start each following line with an asterisk. Level: required. Source: [Coding conventions, Documentation comments](https://kotlinlang.org/docs/coding-conventions.html#documentation-comments). Check: violation `/\*\*[ \t]+[^ \t].*[^/ \t]$`
- `kdoc-no-param-return` Avoid `@param` and `@return` tags. Put the descriptions of the parameters and of the return value in the comment text, unless a long description needs the tags. Level: recommended. Source: [Coding conventions, Documentation comments](https://kotlinlang.org/docs/coding-conventions.html#documentation-comments). Check: review
- `kdoc-deprecated` KDoc does not support the `@deprecated` tag. Use the `@Deprecated` annotation instead. Level: required. Source: [Document Kotlin code: KDoc, Block tags](https://kotlinlang.org/docs/kotlin-doc.html#block-tags). Check: violation `@deprecated\b`
- `kdoc-public-api` In libraries, give KDoc for all public members, except overrides that need no new documentation. Level: recommended. Source: [Coding conventions, Coding conventions for libraries](https://kotlinlang.org/docs/coding-conventions.html#coding-conventions-for-libraries). Check: review

## Redundant syntax

- `semicolons` Omit semicolons whenever possible. Level: required. Source: [Coding conventions, Semicolons](https://kotlinlang.org/docs/coding-conventions.html#semicolons). Check: violation `;[ \t]*$`
- `unit-return-omit` If a function returns `Unit`, omit the return type. Level: recommended. Source: [Coding conventions, Unit return type](https://kotlinlang.org/docs/coding-conventions.html#unit-return-type). Check: violation `\bfun [^(]*\([^)]*\)\s*: Unit\b`
- `no-redundant-syntax` Do not leave unnecessary syntax in code just for clarity, and omit the syntax that the IDE highlights as redundant. Level: required. Source: [Coding conventions, Avoid redundant constructs](https://kotlinlang.org/docs/coding-conventions.html#avoid-redundant-constructs). Check: review
