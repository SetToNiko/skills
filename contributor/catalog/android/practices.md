# Android practices

The architecture recommendations of Google for Android apps.

## Layered architecture

- `ui-no-data-source` Composables and ViewModels do not use a data source directly. They get the app data through a repository. Level: required. Source: [Recommendations for Android architecture, Layered architecture](https://developer.android.com/topic/architecture/recommendations#layered-architecture). Check: review
- `repo-per-type` Make one repository for each type of data, also when it has only one data source. Level: required. Source: [Recommendations for Android architecture, Layered architecture](https://developer.android.com/topic/architecture/recommendations#layered-architecture). Check: review
- `layer-coroutines` Use coroutines and flows for the communication between layers. Level: required. Source: [Recommendations for Android architecture, Layered architecture](https://developer.android.com/topic/architecture/recommendations#layered-architecture). Check: review
- `domain-reuse` Use a domain layer with use cases when several ViewModels use the same business logic, or when the business logic of a ViewModel is complex. Level: recommended. Source: [Recommendations for Android architecture, Layered architecture](https://developer.android.com/topic/architecture/recommendations#layered-architecture). Check: review
- `single-activity` Use a single activity with Navigation when the app has more than one screen. Level: required. Source: [Recommendations for Android architecture, UI layer](https://developer.android.com/topic/architecture/recommendations#ui-layer). Check: review
- `udf` Use unidirectional data flow: ViewModels expose the UI state, and receive the actions of the UI through method calls. Level: required. Source: [Recommendations for Android architecture, UI layer](https://developer.android.com/topic/architecture/recommendations#ui-layer). Check: review
- `ui-no-events` Do not send events from the ViewModel to the UI. Process the event in the ViewModel, and update the state. Level: required. Source: [Recommendations for Android architecture, UI layer](https://developer.android.com/topic/architecture/recommendations#ui-layer). Check: review
- `ssot` Give each new data type a single source of truth that exposes its data as an immutable type. Level: recommended. Source: [App architecture, Single source of truth](https://developer.android.com/topic/architecture#single-source-of-truth). Check: review

## ViewModel

- `vm-no-lifecycle` Keep ViewModels independent of the Android lifecycle. Do not give them an `Activity`, a `Context`, or `Resources`. Level: required. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review
- `vm-screen-level` Use ViewModels only at the screen level, for example in a screen composable or a navigation destination, and not in reusable UI. Level: required. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review
- `vm-no-androidviewmodel` Use the class `ViewModel`, not `AndroidViewModel`, and do not use the class `Application` in a ViewModel. Level: recommended. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: violation `AndroidViewModel\b`
- `vm-coroutines` The ViewModel gets data through Kotlin flows, and runs actions through `suspend` functions in `viewModelScope`. Level: required. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review
- `uistate-single` Expose the data to the UI through one `uiState` property. Use several properties only for data that is not related. Level: recommended. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review
- `uistate-stateflow` Expose `uiState` as a read-only `StateFlow`, not as a public `MutableStateFlow`. Level: recommended. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: violation `\bval uiState: MutableStateFlow`
- `uistate-statein` When `uiState` comes from a data stream, make it with `stateIn` and `SharingStarted.WhileSubscribed(5000)`. Level: recommended. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review

## UI state and lifecycle

- `lifecycle-collect` Collect the UI state with `collectAsStateWithLifecycle`, not `collectAsState`. Level: required. Source: [Recommendations for Android architecture, UI layer](https://developer.android.com/topic/architecture/recommendations#ui-layer). Check: violation `\.collectAsState\(`
- `no-activity-callbacks` Do not override the lifecycle methods of an Activity, such as `onResume`, for UI tasks. Level: required. Source: [Recommendations for Android architecture, Lifecycle](https://developer.android.com/topic/architecture/recommendations#lifecycle). Check: violation `override fun on(Start|Resume|Pause|Stop)\(`
- `lifecycle-effects` For work that depends on the lifecycle, use `LifecycleStartEffect`, `LifecycleResumeEffect`, `repeatOnLifecycle`, or `collectAsStateWithLifecycle`, not the callbacks of an Activity. Level: required. Source: [Recommendations for Android architecture, Lifecycle](https://developer.android.com/topic/architecture/recommendations#lifecycle). Check: review
- `plain-state-holder` Use plain state holder classes for the complexity of reusable UI components, so that a parent can hoist and control the state. Level: required. Source: [Recommendations for Android architecture, ViewModel](https://developer.android.com/topic/architecture/recommendations#viewmodel). Check: review

## Dependencies and app components

- `di-constructor` Use dependency injection, and use constructor injection when possible. Level: required. Source: [Recommendations for Android architecture, Handle dependencies](https://developer.android.com/topic/architecture/recommendations#handle-dependencies). Check: review
- `scope-container` Scope a type to a dependency container when it holds shared mutable data, or when it is expensive to make and widely used. Level: required. Source: [Recommendations for Android architecture, Handle dependencies](https://developer.android.com/topic/architecture/recommendations#handle-dependencies). Check: review
- `hilt-complex` Use Hilt in complex apps, for example apps with ViewModels on several screens, WorkManager, or ViewModels scoped to the navigation back stack. Use Hilt or manual injection in simple apps. Level: recommended. Source: [Recommendations for Android architecture, Handle dependencies](https://developer.android.com/topic/architecture/recommendations#handle-dependencies). Check: review
- `app-components-android` Only the app components use the APIs of the Android framework SDK, such as `Context` or `Toast`. Level: recommended. Source: [App architecture, General best practices](https://developer.android.com/topic/architecture#general-best-practices). Check: review
- `no-data-in-components` Do not keep app data or state in app components such as activities, services, and broadcast receivers. Level: required. Source: [App architecture, Variable launch conditions](https://developer.android.com/topic/architecture#variable-launch-conditions). Check: review

## Testing

- `test-viewmodels` Write unit tests for the ViewModels, also for their flows. Level: required. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing). Check: review
- `test-data` Write unit tests for the data layer: the repositories and the data sources. Level: required. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing). Check: review
- `test-navigation` Write UI navigation tests that can run as regression tests in CI. Level: required. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing). Check: review
- `test-fakes` Prefer fakes to mocks. Level: required. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing). Check: review
- `test-stateflow` Check the `value` property of a `StateFlow` when possible, and use `WhileSubscribed` in the test. Level: required. Source: [Recommendations for Android architecture, Testing](https://developer.android.com/topic/architecture/recommendations#testing). Check: review
