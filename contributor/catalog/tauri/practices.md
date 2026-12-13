# Tauri practices

## Commands

- `one-invoke-handler` Call `invoke_handler` only one time, because the builder uses only the last call. Level: required. Source: [Calling Rust from the Frontend, Creating Multiple Commands](https://v2.tauri.app/develop/calling-rust/#creating-multiple-commands). Check: review
- `one-generate-handler` Give all commands to one call of `tauri::generate_handler!`. Level: required. Source: [Calling Rust from the Frontend, Creating Multiple Commands](https://v2.tauri.app/develop/calling-rust/#creating-multiple-commands). Check: review
- `serialize-io` The arguments of a command must implement `serde::Deserialize`. All return values must implement `serde::Serialize`, and the errors too. Level: required. Source: [Calling Rust from the Frontend, Error Handling](https://v2.tauri.app/develop/calling-rust/#error-handling). Check: review
- `result-for-errors` When a command can fail, return a `Result`. The promise of `invoke` then rejects with the error. Level: recommended. Source: [Calling Rust from the Frontend, Error Handling](https://v2.tauri.app/develop/calling-rust/#error-handling). Check: review
- `custom-error-type` Make an error type that implements `serde::Serialize`, so that all possible errors are explicit. Exception: a simple case can change the error to a `String` with `map_err`. Level: recommended. Source: [Calling Rust from the Frontend, Error Handling](https://v2.tauri.app/develop/calling-rust/#error-handling). Check: review
- `thiserror-serialize` For an error type that uses `thiserror`, implement `serde::Serialize` manually. Level: required. Source: [Calling Rust from the Frontend, Error Handling](https://v2.tauri.app/develop/calling-rust/#error-handling). Check: review
- `async-heavy-work` Use an async command for heavy work, so that the UI does not stop. A command without `async` runs on the main thread. Level: recommended. Source: [Calling Rust from the Frontend, Async Commands](https://v2.tauri.app/develop/calling-rust/#async-commands). Check: review
- `async-borrowed-args` An async command cannot have borrowed arguments such as `&str` or `State<'_, T>` with a plain return type. Use owned types, or return a `Result`. Level: required. Source: [Calling Rust from the Frontend, Async Commands](https://v2.tauri.app/develop/calling-rust/#async-commands). Check: review
- `large-data-response` Return a large array buffer with `tauri::ipc::Response`, because large JSON data makes the app slow. Level: recommended. Source: [Calling Rust from the Frontend, Returning Array Buffers](https://v2.tauri.app/develop/calling-rust/#returning-array-buffers). Check: review

## State

- `no-arc-state` Do not wrap managed state in `Arc`, because Tauri does this for you. Level: recommended. Source: [State Management, Do you need Arc?](https://v2.tauri.app/develop/state-management/#do-you-need-arc). Check: violation `\.manage\(\s*(?:std::sync::)?Arc::new\(|\bState<\s*'_\s*,\s*(?:std::sync::)?Arc<`
- `std-mutex-default` Use the `Mutex` of the standard library for state. Use an async mutex only when you keep the guard across an `.await` point, or for shared IO resources. Level: recommended. Source: [State Management, When to use an async mutex](https://v2.tauri.app/develop/state-management/#when-to-use-an-async-mutex). Check: review
- `state-type-match` Use the exact managed type in each `State` parameter, because the compiler does not find a wrong type. Use a type alias, and do not wrap the alias in a second `Mutex`. Level: required. Source: [State Management, Mismatching Types](https://v2.tauri.app/develop/state-management/#mismatching-types). Check: review
- `apphandle-to-threads` Move a clone of the `AppHandle` into a thread, not the state. Level: recommended. Source: [State Management, Do you need Arc?](https://v2.tauri.app/develop/state-management/#do-you-need-arc). Check: review

## Events and channels

- `unlisten-on-unmount` Always call the `unlisten` function when the context of the listener ends, for example when a component unmounts. Exception: a page reload or a navigation to a different URL removes the listeners, but an SPA router does not. Level: required. Source: [Calling Rust from the Frontend, Listening to Events](https://v2.tauri.app/develop/calling-rust/#listening-to-events). Check: review
- `await-listen` Await the promise of `listen` before you call `unlisten()`. Without the await, `unlisten` holds the promise, and the call gives a `TypeError`. Level: required. Source: [Calling Rust from the Frontend, Don't call unlisten() before the listener resolves](https://v2.tauri.app/develop/calling-rust/#dont-call-unlisten-before-the-listener-resolves). Check: violation `(?:const|let|var)\s+\w+\s*=\s*(?:listen|once)(?:<[^(]*>)?\(`
- `channels-for-streams` Use a channel, not events, to stream data or to send ordered data at a high rate. The event system is not for low latency or high throughput. Level: recommended. Source: [Calling the Frontend from Rust, Event System](https://v2.tauri.app/develop/calling-frontend/#event-system). Check: review
- `eval-serialize` When a script for `eval` needs input from Rust, use the crate `serialize-to-javascript`. Level: recommended. Source: [Calling the Frontend from Rust, Evaluating JavaScript](https://v2.tauri.app/develop/calling-frontend/#evaluating-javascript). Check: violation `\.eval\(\s*&?format!\(`

## Security

- `csp-set` Set a CSP in the Tauri configuration, because Tauri enables the CSP protection only when the configuration has a CSP. Level: recommended. Source: [Content Security Policy](https://v2.tauri.app/security/csp/#_top). Check: violation `"csp"\s*:\s*null`
- `csp-restricted` Make the CSP as restricted as possible. Let the webview load assets only from hosts that you trust. Level: recommended. Source: [Content Security Policy](https://v2.tauri.app/security/csp/#_top). Check: review
- `no-remote-scripts` Do not load remote content, such as scripts from a CDN, because it is a path for attacks. Level: recommended. Source: [Content Security Policy](https://v2.tauri.app/security/csp/#_top). Check: violation `<script\b[^>]*\bsrc\s*=\s*["']?(?:https?:)?//`
- `keep-csp-modification` Do not set `dangerousDisableAssetCspModification`. Without the CSP sources of Tauri, the app can be open to XSS attacks. Exception: you know the result and you configured the CSP correctly. Level: recommended. Source: [Configuration reference, dangerousDisableAssetCspModification](https://v2.tauri.app/reference/config/#dangerousdisableassetcspmodification). Check: violation `"dangerousDisableAssetCspModification"\s*:\s*(?:true|\[)`
- `isolation-pattern` Use the isolation pattern when the app can use it. Keep the isolation app simple, with a minimum of dependencies. Level: recommended. Source: [Isolation Pattern, When](https://v2.tauri.app/concept/inter-process-communication/isolation/#when). Check: review
- `remote-access-careful` Think carefully before you give remote URLs access to commands. On Linux and Android, Tauri cannot see the difference between a request from an embedded `<iframe>` and the window. Level: recommended. Source: [Capabilities, Remote API Access](https://v2.tauri.app/security/capabilities/#remote-api-access). Check: review
- `capability-merge` A window or webview in more than one capability gets the permissions of all these capabilities. The boundaries depend on window labels, not on titles. Level: recommended. Source: [Capabilities](https://v2.tauri.app/security/capabilities/#_top). Check: review
- `commands-all-windows` All registered commands are available to all windows by default. Use `AppManifest::commands` to limit them. Level: recommended. Source: [Capabilities](https://v2.tauri.app/security/capabilities/#_top). Check: review
- `check-boundary-data` Examine and strictly define all data that goes across the trust boundary between the webview and the Rust core. Capabilities do not stop insecure Rust code, lax scopes, or wrong scope checks in commands. Level: recommended. Source: [Security, Trust Boundaries](https://v2.tauri.app/security/#trust-boundaries). Check: review

## Plugins

- `grant-in-capability` Refer to a permission in a capability to give it to a window or a webview. The frontend cannot call the commands of a plugin without a permission. Level: required. Source: [Permissions](https://v2.tauri.app/security/permissions/#_top). Check: review
- `plugin-default-commands` In a plugin, put the commands that the plugin needs in the `default` permission set. Level: recommended. Source: [Plugin Development, Command Permissions](https://v2.tauri.app/develop/plugins/#command-permissions). Check: review

## SvelteKit frontend

- `sveltekit-adapter-static` Use `@sveltejs/adapter-static` for SSG or SPA, because Tauri does not support a server. Level: required. Source: [SvelteKit, Checklist](https://v2.tauri.app/start/frontend/sveltekit/#checklist). Check: violation `["']@sveltejs/adapter-(?:auto|node|vercel|netlify|cloudflare[\w-]*)["']`
- `sveltekit-spa-mode` Use SPA mode without prerendering, so that the `load` functions run only in the webview. During a prerender build, `load` functions cannot use the Tauri APIs. Level: recommended. Source: [SvelteKit, Checklist](https://v2.tauri.app/start/frontend/sveltekit/#checklist). Check: violation `export\s+const\s+prerender\s*=\s*(?:true|["']auto["'])`
- `sveltekit-ssr-off` Set `export const ssr = false` in the root `src/routes/+layout.ts`, so that the code can use the Tauri API without client checks. Exception: the static adapter does not require SSR off for the full app. Level: recommended. Source: [SvelteKit, Disable SSR](https://v2.tauri.app/start/frontend/sveltekit/#disable-ssr). Check: violation `export\s+const\s+ssr\s*=\s*true`
- `sveltekit-frontend-dist` In a SvelteKit project, set `frontendDist` in `tauri.conf.json` to the `build/` folder. Level: recommended. Source: [SvelteKit, Checklist](https://v2.tauri.app/start/frontend/sveltekit/#checklist). Check: review

## Tests

- `clear-mocks` Call `clearMocks()` after each test run, so that the mock state of one test does not go into the next test. Level: required. Source: [Mock Tauri APIs, IPC Requests](https://v2.tauri.app/develop/tests/mocking/#ipc-requests). Check: review
- `mock-window-props` `mockWindows()` makes only the windows. For window properties, use `mockIPC()` too. Level: recommended. Source: [Mock Tauri APIs, Windows](https://v2.tauri.app/develop/tests/mocking/#windows). Check: review
