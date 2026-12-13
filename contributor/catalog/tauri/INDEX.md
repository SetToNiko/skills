# Tauri

- **Kind:** framework
- **Applies when:** the dependency `tauri` is in `Cargo.toml`, or `@tauri-apps/api` is in `deno.json` or `package.json`
- **Builds on:** `rust`, `typescript`
- **Version:** Tauri 2.12 (docs read on 2026-12-10)
- **Sources:** Commands and state: [Calling Rust from the Frontend](https://v2.tauri.app/develop/calling-rust/), [Calling the Frontend from Rust](https://v2.tauri.app/develop/calling-frontend/), [State Management](https://v2.tauri.app/develop/state-management/). Security: [Security](https://v2.tauri.app/security/), [Capabilities](https://v2.tauri.app/security/capabilities/), [Permissions](https://v2.tauri.app/security/permissions/), [Content Security Policy](https://v2.tauri.app/security/csp/), [Isolation Pattern](https://v2.tauri.app/concept/inter-process-communication/isolation/). Project: [SvelteKit](https://v2.tauri.app/start/frontend/sveltekit/), [Project Structure](https://v2.tauri.app/start/project-structure/), [Configuration Files](https://v2.tauri.app/develop/configuration-files/), [Configuration reference](https://v2.tauri.app/reference/config/). Plugins and tools: [Plugin Development](https://v2.tauri.app/develop/plugins/), [CLI reference](https://v2.tauri.app/reference/cli/), [tauri::path::PathResolver](https://docs.rs/tauri/latest/tauri/path/struct.PathResolver.html). Tests: [Tests](https://v2.tauri.app/develop/tests/), [Mock Tauri APIs](https://v2.tauri.app/develop/tests/mocking/), [WebDriver](https://v2.tauri.app/develop/tests/webdriver/), [tauri::test](https://docs.rs/tauri/latest/tauri/test/index.html)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | Tauri features in three tiers (commands, invoke, state, events, capabilities, paths, plugins, security, mocks), with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | Names of command arguments, commands, permissions, plugins, windows, and the app identifier | You write commands or configuration, or you review them |
| `organization.md` | `src-tauri/`, `lib.rs` and `main.rs`, capability and permission files, configuration files | You add commands, capabilities, plugins, or configuration |
| `tools.md` | The Tauri CLI, `tauri-build`, the mock runtime, the API mocks, WebDriver, CI | You set up or check the tools of a project |
| `practices.md` | Commands, errors, async commands, state, events, channels, security, SvelteKit, tests | You write Tauri code, or you review it |

This catalog does not repeat the Rust or the TypeScript rules. Read `rust/` and `typescript/` too.
