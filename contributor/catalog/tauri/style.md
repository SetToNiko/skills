# Tauri style

These rules add to the Rust and the TypeScript style for Tauri code and configuration.

## Command arguments

- `arg-camel-case` Give the arguments of a command from JavaScript as a JSON object with camelCase keys. Exception: a command with `#[tauri::command(rename_all = "snake_case")]` takes snake_case keys. Level: recommended. Source: [Calling Rust from the Frontend, Passing Arguments](https://v2.tauri.app/develop/calling-rust/#passing-arguments). Check: violation `\binvoke\b[^;]*[{,]\s*[a-z][a-z0-9]*_[a-z0-9_]*\s*[:,}]`

## Command names

- `command-name-unique` Give each command a unique name. The module does not scope the name, so two commands in different modules must have different names. Level: required. Source: [Calling Rust from the Frontend, Defining Commands in a Separate Module](https://v2.tauri.app/develop/calling-rust/#defining-commands-in-a-separate-module). Check: review

## Permission identifiers

- `permission-id-chars` Use only lowercase ASCII letters in the name of a permission identifier, with 116 characters or fewer. Level: required. Source: [Permissions, Permission Identifier](https://v2.tauri.app/security/permissions/#permission-identifier). Check: violation `"[a-z0-9-]*[A-Z_][A-Za-z0-9_-]*:(?:default|allow-[\w-]+|deny-[\w-]+)"`
- `permission-id-form` Write `<name>:default` for the default permission, and `<name>:<command-name>` for the permission of one command. Level: required. Source: [Permissions, Permission Identifier](https://v2.tauri.app/security/permissions/#permission-identifier). Check: review

## Plugin names

- `plugin-crate-prefix` Give a plugin crate the prefix `tauri-plugin-`, and give its JavaScript package the name `tauri-plugin-{plugin-name}-api`. Level: recommended. Source: [Plugin Development, Naming Convention](https://v2.tauri.app/develop/plugins/#naming-convention). Check: review
- `plugin-name-chars` Use only lowercase ASCII letters, digits, and hyphens in a plugin identifier. Do not start or end it with a hyphen. Level: required. Source: [Plugin Development, Identifier Rules](https://v2.tauri.app/develop/plugins/#identifier-rules). Check: review

## Window labels

- `window-label-alnum` A window label must be alphanumeric. Level: required. Source: [Configuration reference, label](https://v2.tauri.app/reference/config/#label). Check: violation `"label"\s*:\s*"[A-Za-z0-9]*[^A-Za-z0-9"][^"]*"`
- `window-label-unique` Give each window a unique label when the app has more than one window. Level: required. Source: [Configuration reference, label](https://v2.tauri.app/reference/config/#label). Check: review

## App identifier

- `identifier-reverse-domain` Write the app identifier in reverse domain name notation, such as `com.tauri.example`. Use only alphanumeric characters, hyphens, and periods. Level: required. Source: [Configuration reference, identifier](https://v2.tauri.app/reference/config/#identifier). Check: review
- `identifier-unique` The app identifier must be unique across applications, because the system uses it as the bundle ID. Level: required. Source: [Configuration reference, identifier](https://v2.tauri.app/reference/config/#identifier). Check: review
- `identifier-not-default` Change the default identifier `com.tauri.dev` before you build the app. `tauri build` does not accept it. Level: required. Source: [Configuration reference, identifier](https://v2.tauri.app/reference/config/#identifier). Check: violation `"identifier"\s*:\s*"com\.tauri\.dev"`
- `product-name-changed` Change the default `productName` before you publish the app, because the user's system shows this name. Level: required. Source: [Configuration reference, productName](https://v2.tauri.app/reference/config/#productname). Check: review
