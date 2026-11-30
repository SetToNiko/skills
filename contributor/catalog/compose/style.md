# Compose style

These rules add to the Kotlin style (`kotlin/style.md`) for Compose code. Where the API guidelines separate library code from app code, a rule for library authors only has the level `recommended`.

## Composable names

- `unit-noun` Name a composable that returns `Unit` in PascalCase, with a noun, not a verb or a verb phrase. Level: recommended. Source: [Compose API guidelines, Naming Unit @Composable functions as entities](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#naming-unit-composable-functions-as-entities). Overrides: kotlin/name-function-camel. Check: review
- `value-camel` Name a composable that returns a value in camelCase, as a normal Kotlin function. Level: recommended. Source: [Compose API guidelines, Naming @Composable functions that return values](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#naming-composable-functions-that-return-values). Check: review
- `no-type-name` Do not give a composable that returns a value the PascalCase name of its return type. Level: recommended. Source: [Compose API guidelines, Naming @Composable functions that return values](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#naming-composable-functions-that-return-values). Check: review
- `remember-prefix` Start the name of a composable factory with `remember` when it remembers the mutable object that it returns. Level: recommended. Source: [Compose API guidelines, Naming @Composable functions that remember {} the objects they return](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#naming-composable-functions-that-remember--the-objects-they-return). Check: review

## Parameters

- `modifier-name` Name the modifier parameter `modifier`, with the type `Modifier`. Level: recommended. Source: [Compose API guidelines, Elements accept and respect a Modifier parameter](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#elements-accept-and-respect-a-modifier-parameter). Check: review
- `modifier-default` Give the `modifier` parameter the default `Modifier`, with no other modifier in the default. Level: recommended. Source: [Compose component API guidelines, modifier parameter](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md#modifier-parameter). Check: violation `\bmodifier:\s*Modifier\s*=\s*Modifier\.\w`
- `modifier-once` A composable has only one `Modifier` parameter. Level: recommended. Source: [Compose component API guidelines, modifier parameter](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md#modifier-parameter). Check: violation `:\s*Modifier\b[^)]*,\s*\w+\s*:\s*Modifier\b`
- `modifier-first-in-chain` Apply the received `modifier` first in the chain, and add the other modifiers after it. Level: recommended. Source: [Compose API guidelines, Elements accept and respect a Modifier parameter](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#elements-accept-and-respect-a-modifier-parameter). Check: violation `\bModifier\.\w+(?:\([^)]*\))?\.then\(\s*modifier\s*\)`
- `modifier-no-extra-param` Do not add an optional parameter for a behavior that a Modifier can give. Level: recommended. Source: [Compose component API guidelines, Parameters vs. Modifier on the component](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md#parameters-vs-modifier-on-the-component). Check: review
- `param-order` Order the parameters: the required ones, then `modifier`, then the optional ones, then the trailing `@Composable` content lambda. Level: recommended. Source: [Compose component API guidelines, Parameters order](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md#parameters-order). Check: review
- `emit-xor-return` A composable emits UI or returns a value, never both. Pass callbacks or state in as parameters. Level: recommended. Source: [Compose API guidelines, Emit XOR return a value](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#emit-xor-return-a-value). Check: review

## CompositionLocals

- `local-name` Name a CompositionLocal after its value with the prefix `Local`, such as `LocalTheme`. Do not use "Local" or "CompositionLocal" as a suffix. Level: recommended. Source: [Compose API guidelines, Naming CompositionLocals](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#naming-compositionlocals). Check: violation `\bval\s+\w+(?:Local|CompositionLocal)\s*=\s*(?:static)?[cC]ompositionLocalOf`

## Slot APIs

- `slot-content-name` Name the main `@Composable` content parameter `content`. Level: recommended. Source: [Compose API guidelines, Compose UI layouts](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#compose-ui-layouts). Check: review
- `slot-last` Put the main `@Composable` content parameter last, so that the trailing lambda syntax works. Level: recommended. Source: [Compose API guidelines, Compose UI layouts](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#compose-ui-layouts). Check: review
