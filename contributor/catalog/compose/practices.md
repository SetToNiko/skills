# Compose practices

## State hoisting

- `hoist-lowest-reader` Hoist the state to at least the lowest common parent of all composables that read it. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review
- `hoist-highest-writer` Hoist the state to at least the highest level that can change it. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review
- `hoist-together` Hoist two states together when the same events change both. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review
- `value-and-event` Pass the state down as a `value` parameter, and pass the change requests up as an event lambda such as `onValueChange`. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review
- `specific-events` Use a more specific event lambda when it fits the composable better than `onValueChange`. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review

## Remember and saved state

- `remember-keys` Always give each input of a `remember` calculation as a key. Level: required. Source: [Compose performance best practices, Use remember to minimize expensive calculations](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-remember-to-minimize-expensive-calculations). Check: review
- `remember-cost` Use `remember` only for expensive calculations, large allocations, or when the identity of the object must stay. Level: recommended. Source: [Compose performance best practices, Use remember to minimize expensive calculations](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-remember-to-minimize-expensive-calculations). Check: review
- `calc-outside` Move expensive calculations out of the composable when possible. Level: recommended. Source: [Compose performance best practices, Use remember to minimize expensive calculations](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-remember-to-minimize-expensive-calculations). Check: review
- `saveable-config-change` Use `rememberSaveable` for state that must stay after a configuration change, because `remember` does not keep it. Level: required. Source: [State and Jetpack Compose, Restoring state in Compose](https://developer.android.com/develop/ui/compose/state#restoring-state-in-compose). Check: review
- `observable-state` Do not use mutable collections that Compose cannot observe, such as `mutableListOf()` or `ArrayList`, as state. Keep immutable values in an observable State. Level: recommended. Source: [State and Jetpack Compose, State in composables](https://developer.android.com/develop/ui/compose/state#state-in-composables). Check: violation `remember\s*\{\s*(?:mutableListOf|ArrayList\b|mutableSetOf|mutableMapOf)`
- `minimal-body` Do as little calculation as possible in the body of a composable, because a composable can run in each frame. Level: recommended. Source: [Compose performance best practices, Use remember to minimize expensive calculations](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-remember-to-minimize-expensive-calculations). Check: review

## Derived state

- `derived-state-use` Use derived state when a state changes often, but only some changes need a recomposition. Level: recommended. Source: [Compose performance best practices, Use computedStateOf or derivedStateOf to limit recompositions](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-computedstateof-or-derivedstateof-to-limit-recompositions). Check: review
- `derived-keys` Do not give the snapshot state values that `derivedStateOf` reads as `remember` keys. Level: recommended. Source: [Compose performance best practices, Use computedStateOf or derivedStateOf to limit recompositions](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-computedstateof-or-derivedstateof-to-limit-recompositions). Check: review
- `no-produce-snapshotflow` Avoid `produceState` with `snapshotFlow` for a synchronous derivation of state. Level: recommended. Source: [Compose performance best practices, Use computedStateOf or derivedStateOf to limit recompositions](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-computedstateof-or-derivedstateof-to-limit-recompositions). Check: violation `produceState.*snapshotFlow`

## Deferred reads

- `defer-state-read` When only a deep child needs a hoisted state value, pass a lambda, and read the value in the child. Level: recommended. Source: [Compose performance best practices, Defer reads as long as possible](https://developer.android.com/develop/ui/compose/performance/bestpractices#defer-reads-as-long-as-possible). Check: review
- `lambda-modifiers` When a modifier gets a State that changes often, use the lambda version of the modifier, such as `offset { }` or `drawBehind { }`. Level: recommended. Source: [Compose performance best practices, Defer reads as long as possible](https://developer.android.com/develop/ui/compose/performance/bestpractices#defer-reads-as-long-as-possible). Check: review

## Backwards writes

- `no-backward-write` Write to a state only as the result of an event. Never write to a state during the composition. Level: required. Source: [Compose performance best practices, Avoid backwards writes](https://developer.android.com/develop/ui/compose/performance/bestpractices#avoid-backwards-writes). Check: review

## Stability

- `stable-equals` In a custom `equals()` of a `@Stable` type, `a.equals(b)` must always give the same result for the same two references. Level: required. Source: [Compose API guidelines, Stable types](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#stable-types). Check: review
- `stable-annotate` A library annotates the `@Stable` and `@Immutable` types of its public API correctly. Level: recommended. Source: [Compose API guidelines, Stable types](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#stable-types). Check: review

## Lazy layouts

- `lazy-stable-keys` Give each item of a lazy layout a stable, unique key. Level: recommended. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: violation `\bitems\(\s*(?:items\s*=\s*)?[\w.]+\s*\)\s*\{`
- `lazy-key-type` Never use list indexes or `hashCode()` as keys of lazy items. Level: required. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: violation `key\s*=\s*\{[^}]*(?:hashCode\(\)|\bindex\b)`
- `lazy-content-type` Always give `contentType` for lazy lists with items of different types. Level: required. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: review
- `lazy-index-of` Do not call `indexOf` in an `items` block. Use `itemsIndexed`. Level: recommended. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: review
- `lazy-small-list` Use `Row` or `Column` with `forEach` for small lists with a fixed size, such as 1 to 10 items. Level: recommended. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: review
- `lazy-hoist-reads` Collect the shared Flow values and read the CompositionLocal values one time above the lazy layout, then pass them down. Level: recommended. Source: [Compose performance best practices, Use lazy layout keys and content types](https://developer.android.com/develop/ui/compose/performance/bestpractices#use-lazy-layout-keys-and-content-types). Check: review
