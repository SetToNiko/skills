# Compose organization

## State holders

- `state-holder` When a composable gets more state or logic, move it into a state holder class. Level: recommended. Source: [State and Jetpack Compose, State holders in Compose](https://developer.android.com/develop/ui/compose/state#state-holders-in-compose). Check: review

## Stateful and stateless

- `stateless-pair` Give a reusable composable a stateful and a stateless version. Level: recommended. Source: [State and Jetpack Compose, Stateful versus stateless](https://developer.android.com/develop/ui/compose/state#stateful-versus-stateless). Check: review
- `screen-content-split` Keep the state in a parent composable, and pass it into a stateless content composable. Level: recommended. Source: [State and Jetpack Compose, State hoisting](https://developer.android.com/develop/ui/compose/state#state-hoisting). Check: review

## Component design

- `one-problem` Each component solves one problem only. Level: recommended. Source: [Compose component API guidelines, Component's purpose](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-component-api-guidelines.md#components-purpose). Check: review
- `layout-scope-modifiers` Define parent-data modifiers on a layout scope, not as top-level functions. Level: recommended. Source: [Compose API guidelines, Parent data and layout-scoped Modifiers](https://github.com/androidx/androidx/blob/androidx-main/compose/docs/compose-api-guidelines.md#parent-data-and-layout-scoped-modifiers). Check: review
