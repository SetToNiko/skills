# Android features

## Files

`*.kt`, `*.java`

## Exclude

`*.gradle.kts`, `Example*Test.kt`, `ExampleInstrumentedTest.kt`

## Basic

- `activity` Activities. Detect: `:\s*(ComponentActivity|AppCompatActivity|Activity)\(\)`
- `viewmodel` ViewModel classes. Detect: `:\s*ViewModel\(\)`
- `resources` Resource references such as R.string and R.drawable. Detect: `\bR\.(string|drawable|color|dimen|raw)\.`

## Intermediate

- `viewmodel-scope` Coroutines in viewModelScope. Detect: `\bviewModelScope\b`
- `ui-state-flow` UI state as StateFlow in a ViewModel. Detect: `\bMutableStateFlow\b`
- `room` Room database, entities, and DAOs. Detect: `@(Entity|Dao|Database)\b`
- `navigation` Navigation with a NavHost. Detect: `\b(NavHost|rememberNavController)\b`
- `lifecycle-aware` Lifecycle-aware collection and effects. Detect: `\b(collectAsStateWithLifecycle|repeatOnLifecycle|LifecycleStartEffect|LifecycleResumeEffect)\b`

## Advanced

- `hilt` Dependency injection with Hilt. Detect: `@(HiltAndroidApp|AndroidEntryPoint|HiltViewModel)\b`
- `work-manager` Background work with WorkManager. Detect: `\bWorkManager\b`
- `android-viewmodel` AndroidViewModel with the Application. Detect: `:\s*AndroidViewModel\(`
