# Compose features

## Files

`*.kt`

## Exclude

`*.gradle.kts`, `Example*Test.kt`

## Basic

- `composable-fn` Composable functions. Detect: `@Composable`
- `remember` remember. Detect: `\bremember\s*[({]`
- `mutable-state` mutableStateOf and its typed variants. Detect: `\bmutable(?:Int|Long|Float|Double)?StateOf\b`
- `state-hoisting` State hoisting with a value and a change callback. Detect: `\bon\w*Change\s*:\s*\(`
- `modifier-chain` Modifier chains. Detect: `\bModifier\.\w+`
- `lazy-layout` LazyColumn and the other lazy layouts. Detect: `\bLazy(?:Column|Row|VerticalGrid|HorizontalGrid)\b`

## Intermediate

- `remember-saveable` rememberSaveable. Detect: `\brememberSaveable\b`
- `derived-state` derivedStateOf. Detect: `\b(?:derivedStateOf|computedStateOf)\b`
- `lazy-keys` Keys for the items of a lazy layout. Detect: `\bitems\(.*\bkey\s*=`
- `flow-state` collectAsState and collectAsStateWithLifecycle. Detect: `\bcollectAs(?:StateWithLifecycle|State)\b`
- `lambda-modifier` Lambda modifiers such as offset and drawBehind. Detect: `\.(?:offset|drawBehind|drawWithContent|drawWithCache)\s*\{`
- `slot-content` Slot APIs with a @Composable lambda parameter. Detect: `:\s*@Composable\s*[\w.]*\s*\(`

## Advanced

- `composition-local` CompositionLocal. Detect: `\b(?:static)?[cC]ompositionLocalOf\b|\bCompositionLocalProvider\b`
- `stable-annotation` The annotations @Stable and @Immutable. Detect: `@(?:Stable|Immutable)\b`
- `custom-modifier` Custom Modifier factory functions. Detect: `\bfun\s+Modifier\.\w+`
