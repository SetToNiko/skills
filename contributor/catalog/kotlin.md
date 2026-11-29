# Kotlin

## Files

`*.kt`, `*.kts`

## Exclude

`*.gradle.kts`, `Example*Test.kt`

## Basic

- `fun` Functions. Detect: `\bfun\s+\w+`
- `val-var` Read-only and mutable variables. Detect: `\b(val|var)\s+\w+`
- `class` Classes and constructors. Detect: `\bclass\s+\w+`
- `if-when-expr` if and when as expressions. Detect: `\bwhen\s*(\(|\{)`
- `for-while` for and while loops, ranges. Detect: `\bfor\s*\(.+\bin\b`
- `null-safety` Nullable types, safe calls, and the elvis operator. Detect: `\?\.|\?:`
- `string-templates` String templates. Detect: `"[^"]*\$\{?\w`
- `collections` Standard lists, sets, and maps. Detect: `\b(listOf|mutableListOf|setOf|mapOf|mutableMapOf)\s*[<(]`
- `lambdas` Lambdas and trailing lambdas. Detect: `\{\s*\w+(\s*,\s*\w+)*\s*->`
- `interfaces` Interfaces. Detect: `\binterface\s+\w+`
- `packages-imports` Packages and imports. Detect: `^import\s+`
- `exceptions` try, catch, finally, and throw. Detect: `\b(try\s*\{|catch\s*\()`

## Intermediate

- `data-class` Data classes. Detect: `\bdata\s+class\b`
- `object` Object declarations and companion objects. Detect: `\b(companion\s+)?object\b`
- `enum-class` Enum classes. Detect: `\benum\s+class\b`
- `extension-fun` Extension functions and properties. Detect: `\bfun\s+(<[^>]+>\s*)?[A-Z]\w*(<[^>]*>)?\??\.\w+\s*\(`
- `scope-functions` Scope functions: let, run, with, apply, also. Detect: `\.(let|run|apply|also)\s*\{|\bwith\s*\(`
- `higher-order` Higher-order functions and function types. Detect: `:\s*\(([^()]*)\)\s*->`
- `collection-ops` Collection operations: map, filter, fold, groupBy. Detect: `\.(map|filter|fold|reduce|groupBy|associate|flatMap)\s*[{(]`
- `lateinit-lazy` lateinit and lazy. Detect: `\blateinit\b|\bby\s+lazy\b`
- `default-named-args` Default and named arguments. Detect: `\(\s*\w+\s*=\s*[^=]`
- `generics` Generic classes and functions. Detect: `\b(class|fun|interface)\s+(<[^>]+>\s*)?\w+\s*<\w`
- `visibility` Visibility modifiers: internal, protected, private. Detect: `\b(internal|protected)\s+(fun|val|var|class)\b`
- `annotations` Annotations. Detect: `^\s*@[A-Z]\w*`
- `compose` Jetpack Compose functions. Detect: `@Composable`
- `type-checks-casts` Smart casts, is, and as. Detect: `\bis\s+[A-Z]|\bas\??\s+[A-Z]`

## Advanced

- `sealed` Sealed classes and sealed interfaces. Detect: `\bsealed\s+(class|interface)\b`
- `coroutines` Coroutines and suspend functions. Detect: `\bsuspend\s+fun\b|\b(launch|async|runBlocking|withContext)\s*[({]`
- `flow` Flow and StateFlow. Detect: `\b(Flow|StateFlow|MutableStateFlow|SharedFlow)\s*<|\bflow\s*\{`
- `inline-reified` Inline functions and reified type parameters. Detect: `\binline\s+fun\b|\breified\b`
- `variance` Declaration-site and use-site variance: in, out, star projection. Detect: `<\s*(in|out)\s+\w|<\*>`
- `delegation` Class delegation and property delegates (other than lazy). Detect: `\)\s*:\s*[A-Z]\w*(<[^>]*>)?\s+by\s+\w|\bby\s+(Delegates\.|viewModels|activityViewModels|remember|mutableStateOf)`
- `operator-overload` Operator overloading. Detect: `\boperator\s+fun\b`
- `dsl-receivers` Function types with receivers and type-safe builders. Detect: `\w+\.\(\)\s*->`
- `value-class` Value classes. Detect: `@JvmInline|\bvalue\s+class\b`
- `infix-tailrec` Infix and tailrec functions. Detect: `\b(infix|tailrec)\s+fun\b`
- `reflection` Reflection with KClass and callable references. Detect: `::class\b|\bKClass<`
- `contracts` Kotlin contracts. Detect: `\bcontract\s*\{`
- `expect-actual` Multiplatform expect and actual declarations. Detect: `\b(expect|actual)\s+(fun|class|val|object)\b`
