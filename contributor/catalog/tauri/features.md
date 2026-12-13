# Tauri features

## Files

`*.rs`, `*.ts`, `*.svelte`, `*.json`

## Exclude

`build.rs`, `*.d.ts`, `package.json`, `package-lock.json`, `deno.json`, `deno.lock`, `tsconfig.json`, `jsconfig.json`, `*-schema.json`, `acl-manifests.json`

## Basic

- `command` Commands with the attribute tauri::command. Detect: `#\[tauri::command\b`
- `invoke-handler` Command registration with invoke_handler and generate_handler!. Detect: `\.invoke_handler\(|\bgenerate_handler!`
- `invoke` invoke from @tauri-apps/api/core. Detect: `from\s+["']@tauri-apps/api/core["']|\binvoke(?:<[^(]*>)?\(\s*["'\x60]`
- `builder` The app builder and the entry point. Detect: `tauri::Builder::default\(\)|\bgenerate_context!|tauri::mobile_entry_point`
- `setup-hook` The setup hook of the builder. Detect: `\.setup\(\s*(?:move\s*)?\|`
- `plugin-use` Plugins in the app. Detect: `\.plugin\(\s*tauri_plugin_\w+|@tauri-apps/plugin-[\w-]+`
- `tauri-config` The configuration file tauri.conf.json. Detect: `"(?:frontendDist|devUrl|beforeDevCommand|beforeBuildCommand|productName)"\s*:`
- `capability` Capability files with permissions. Detect: `"(?:core|[a-z][a-z0-9-]*):(?:default|allow-[a-z0-9-]+|deny-[a-z0-9-]+)"`
- `sveltekit-spa` SvelteKit with the static adapter and SSR off. Detect: `export\s+const\s+ssr\s*=\s*false|@sveltejs/adapter-static`

## Intermediate

- `managed-state` Managed state with manage and State. Detect: `\.manage\(|\btauri::State\b|\bState<'_\s*,`
- `command-error` Command errors that serialize. Detect: `impl\s+(?:serde::)?Serialize\s+for\s+\w*Error\b|#\[tauri::command[^\]]*\][^{]*->\s*Result<`
- `app-handle` AppHandle and WebviewWindow in Rust code. Detect: `\b(?:AppHandle|WebviewWindow)\b`
- `app-paths` App paths with the path resolver. Detect: `\.path\(\)\s*\.(?:app_\w+_dir|resolve|parse)\(|\bBaseDirectory::`
- `events` Events with emit and listen. Detect: `\.(?:emit|emit_to|emit_filter|listen|listen_any)\(\s*["']|from\s+["']@tauri-apps/api/event["']|\blisten(?:<[^(]*>)?\(\s*["'\x60]`
- `arg-rename` Command arguments with rename_all. Detect: `#\[tauri::command\(\s*rename_all`
- `window-api` The window and webview APIs of the frontend. Detect: `@tauri-apps/api/(?:window|webview|webviewWindow)["']|\bgetCurrent(?:Webview)?Window\(`
- `csp-config` The Content Security Policy in the configuration. Detect: `"(?:csp|devCsp)"\s*:\s*[{"]`
- `api-mocks` The API mocks of @tauri-apps/api/mocks. Detect: `@tauri-apps/api/mocks|\bmock(?:IPC|Windows)\(|\bclearMocks\(`
- `async-command` Async commands. Detect: `#\[tauri::command\(\s*async\b|#\[tauri::command\]\s*(?:pub\s+)?async\s+fn`

## Advanced

- `channel` Channels for streaming data. Detect: `\bipc::Channel\b|\bChannel<|\bnew\s+Channel(?:<[^(]*>)?\(`
- `raw-ipc` Raw IPC requests and responses. Detect: `\bipc::(?:Request|Response|InvokeBody)\b`
- `isolation` The isolation pattern. Detect: `"use"\s*:\s*"isolation"`
- `remote-capability` Capabilities for remote URLs. Detect: `"remote"\s*:\s*\{`
- `mock-runtime` The mock runtime of tauri::test. Detect: `\btauri::test\b|\bmock_(?:builder|app|context)\(|\bMockRuntime\b`
- `runtime-generic` Code that is generic over the Runtime. Detect: `<R:\s*(?:tauri::)?Runtime>|\b(?:AppHandle|WebviewWindow|App)<R>`
- `eval-js` JavaScript evaluation from Rust. Detect: `\.eval\(\s*(?:&?format!|["&])`
- `plugin-dev` Plugin development. Detect: `\btauri::plugin::Builder\b|\bTauriPlugin<|\bplugin::Builder::new\(`
- `multi-window` More than one window or webview. Detect: `\bWebviewWindowBuilder\b|\bnew\s+WebviewWindow\(|"label"\s*:\s*"`
