# Tauri organization

## Rust project

- `code-in-lib` Put the Rust code and the mobile entry point in `src-tauri/src/lib.rs`. Do not change `main.rs`, because desktop and mobile share the entry point in `lib.rs`. Level: recommended. Source: [Project Structure](https://v2.tauri.app/start/project-structure/#_top). Check: review
- `lib-commands-not-pub` Do not mark a command in `lib.rs` as `pub`, because the generated glue code does not accept it. Level: required. Source: [Calling Rust from the Frontend, Basic Example](https://v2.tauri.app/develop/calling-rust/#basic-example). Check: review
- `module-commands-pub` Mark a command in a separate module as `pub`. Level: recommended. Source: [Calling Rust from the Frontend, Defining Commands in a Separate Module](https://v2.tauri.app/develop/calling-rust/#defining-commands-in-a-separate-module). Check: review
- `module-command-path` In the command list, give the full path of a command in a separate module, such as `commands::my_command`. Level: required. Source: [Calling Rust from the Frontend, Defining Commands in a Separate Module](https://v2.tauri.app/develop/calling-rust/#defining-commands-in-a-separate-module). Check: review
- `cargo-lock-commit` Commit `Cargo.lock` to the source repository, so that each build gets the same dependencies. Level: recommended. Source: [Configuration Files, Cargo.toml](https://v2.tauri.app/develop/configuration-files/#cargotoml). Check: review
- `crate-versions` Keep `tauri` and `tauri-build` on the same latest minor version as the Tauri CLI. This is not strictly necessary. Level: recommended. Source: [Configuration Files, Cargo.toml](https://v2.tauri.app/develop/configuration-files/#cargotoml). Check: review

## Capabilities and permissions

- `capability-dir` Put the capability files in `src-tauri/capabilities`, as JSON or TOML files. Level: required. Source: [Capabilities](https://v2.tauri.app/security/capabilities/#_top). Check: review
- `capability-files-by-id` Put each capability in its own file, and refer to it only by its identifier in `tauri.conf.json`. Level: recommended. Source: [Capabilities](https://v2.tauri.app/security/capabilities/#_top). Check: review
- `capability-list-complete` When `tauri.conf.json` lists capabilities, list each capability that the app uses. The build then uses only the listed capabilities, and not all the files in `capabilities`. Level: required. Source: [Capabilities](https://v2.tauri.app/security/capabilities/#_top). Check: review
- `capability-schema` Set `$schema` of a capability file to a schema that `tauri-build` generates, such as `../gen/schemas/desktop-schema.json`. Level: recommended. Source: [Capabilities, Schema Files](https://v2.tauri.app/security/capabilities/#schema-files). Check: review
- `app-permission-toml` Put the permissions of the app in `src-tauri/permissions/<identifier>.toml`. Write permissions only in TOML. Level: required. Source: [Permissions, Configuration Files](https://v2.tauri.app/security/permissions/#configuration-files). Check: review

## Configuration files

- `platform-config-merge` A platform file such as `tauri.linux.conf.json` replaces each array of the main configuration as a whole. Repeat in it all the array items and window fields that you want to keep. Level: required. Source: [Configuration Files, Platform-specific Configuration](https://v2.tauri.app/develop/configuration-files/#platform-specific-configuration). Check: review
- `config-format-feature` For a JSON5 or a TOML configuration file, add the feature `config-json5` or `config-toml` to `tauri` and to `tauri-build`. Level: required. Source: [Configuration Files, Supported Formats](https://v2.tauri.app/develop/configuration-files/#supported-formats). Check: review
- `plugin-config-section` Put the configuration of a plugin in the `plugins` section of `tauri.conf.json`, under the name of the plugin. Level: required. Source: [Plugin Development, Plugin Configuration](https://v2.tauri.app/develop/plugins/#plugin-configuration). Check: review
