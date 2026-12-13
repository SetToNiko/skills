# Svelte style

These rules add to the TypeScript, JavaScript, HTML, and CSS style for `*.svelte` files and `*.svelte.ts` modules.

## Names

- `component-capital` Give an imported component a name that starts with a capital letter, because Svelte reads a lowercase tag as an HTML element. Level: required. Source: [Basic markup, Tags](https://svelte.dev/docs/svelte/basic-markup#Tags). Check: violation `^\s*import\s+[a-z]\w*\s+from\s+['"][^'"]+\.svelte['"]`
- `event-lowercase` Write the event attributes of DOM elements in lowercase, such as `onclick`. Event attributes are case sensitive: `onClick` listens to an event with the name `Click`. Exception: a custom event that has uppercase letters in its name. Level: recommended. Source: [Basic markup, Events](https://svelte.dev/docs/svelte/basic-markup#Events). Check: violation `<[a-z][a-z0-9]*\s[^>]*\son[A-Z][a-z]+=\{`
- `handler-name` Give a named event handler function a descriptive name. Level: recommended. Source: [Svelte 5 migration guide, Event changes](https://svelte.dev/docs/svelte/v5-migration-guide#Event-changes). Check: review
- `no-dollar-local` Do not start the name of a local variable with `$`. Only a store value has the `$` prefix. Level: required. Source: [Stores](https://svelte.dev/docs/svelte/stores). Check: violation `^\s*(?:let|const|var)\s+\$[A-Za-z_]\w*\s*[=:;]`

## Attributes

- `attribute-no-quotes` Do not put quotes around an attribute value that is one expression, such as `disabled="{x}"`. In Svelte 6, a quoted value becomes a string. Level: recommended. Source: [Basic markup, Element attributes](https://svelte.dev/docs/svelte/basic-markup#Element-attributes). Check: violation `\s[a-zA-Z][\w-]*="\{[^{}"]*\}"`
- `handler-after-spread` Put a local event handler after a spread of props. Before the spread, the spread can overwrite it. Level: required. Source: [Svelte 5 migration guide, Multiple event handlers](https://svelte.dev/docs/svelte/v5-migration-guide#Event-changes-Multiple-event-handlers). Check: violation `\son[a-z]+=\{[^}]*\}[^>]*\{\.\.\.\w+\}`
- `ignore-reason` Use a `svelte-ignore` comment only when you have a good reason to disable the warning. Level: recommended. Source: [Basic markup, Comments](https://svelte.dev/docs/svelte/basic-markup#Comments). Check: review

## Styles

- `global-nested` Write a group of global selectors as a nested `:global { ... }` block, not as a selector such as `.a :global .b`. Level: recommended. Source: [Global styles, :global](https://svelte.dev/docs/svelte/global-styles#:global). Check: violation `:global\s+[.#a-zA-Z\[]`

## Svelte 5 syntax

The Svelte docs tell you to use runes mode for new code, and to avoid the legacy features that have a modern replacement. Svelte 5 still compiles the legacy syntax, so these rules are for new and changed code.

- `runes-mode` Always use runes mode for new code. Level: required. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: review
- `implicit-state` Use `$state` for reactive variables, not the implicit reactivity of a top-level `let`. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: tool `svelte-check`
- `no-export-let` Use `$props` in place of `export let`. Exception: in a `.svelte.ts` module, `export let` is a normal JavaScript export. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `^\s*export\s+let\s+\w+`
- `no-dollar-props` Use `$props` with a rest property in place of `$$props` and `$$restProps`. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `\$\$(?:props|restProps)\b`
- `no-reactive-statement` Use `$derived` or `$effect` in place of a `$:` statement. Use an effect only when no better solution exists. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `^\s*\$:\s*[\w{(]`
- `no-on-directive` Use event attributes such as `onclick={...}` in place of the `on:` directive, and call `event.preventDefault()` in the handler in place of an event modifier. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `\son:[a-zA-Z]+(?:\|[a-zA-Z|]+)?(?:=|\s|/?>|$)`
- `no-event-dispatcher` Use callback props in place of `createEventDispatcher`. Level: recommended. Source: [Svelte 5 migration guide, Component events](https://svelte.dev/docs/svelte/v5-migration-guide#Event-changes-Component-events). Check: violation `\bcreateEventDispatcher\b`
- `no-slot` Use `{#snippet ...}` and `{@render ...}` in place of `<slot>`, the `slot` attribute, `$$slots`, and `<svelte:fragment>`. Exception: a custom element continues to use `<slot />`. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `<slot[\s/>]|\sslot=["'{]|\$\$slots\b|<svelte:fragment\b`
- `no-svelte-component` Use the dynamic component as a tag, such as `<DynamicComponent>`, in place of `<svelte:component this={DynamicComponent}>`. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `<svelte:component\b`
- `no-svelte-self` Import the component into itself and use that name, in place of `<svelte:self>`. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `<svelte:self\b`
- `no-use-action` Use `{@attach ...}` in place of `use:action`. Exception: Svelte older than 5.29. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `\suse:\w+`
- `no-class-directive` Use clsx-style arrays and objects in the `class` attribute in place of the `class:` directive. Exception: Svelte older than 5.16. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features). Check: violation `\sclass:[\w-]+(?:=|\s|/?>|$)`
- `no-script-context` Write `<script module>` in place of `<script context="module">`. Level: recommended. Source: [.svelte files, script module](https://svelte.dev/docs/svelte/svelte-files#script-module). Check: violation `<script\b[^>]*\bcontext=["']module["']`
- `no-const-tag` Use a declaration tag such as `{const x = $derived(y)}` in place of `{@const x = y}`. Exception: Svelte older than 5.56. Level: recommended. Source: [{@const ...}](https://svelte.dev/docs/svelte/@const). Check: violation `\{@const\s`
- `no-debug-tag` Use `$inspect(...)` in place of the deprecated `{@debug ...}` tag. Level: recommended. Source: [{@debug ...}](https://svelte.dev/docs/svelte/@debug). Check: violation `\{@debug\b`
- `no-update-hooks` Use `$effect.pre` in place of `beforeUpdate`, and `$effect` in place of `afterUpdate`. Level: recommended. Source: [Lifecycle hooks, Deprecated: beforeUpdate / afterUpdate](https://svelte.dev/docs/svelte/lifecycle-hooks#Deprecated:-beforeUpdate-afterUpdate). Check: violation `\b(?:beforeUpdate|afterUpdate)\s*\(`
- `no-component-class` Use `mount` or `hydrate` from `svelte` to create a component, not `new Component(...)`. Level: recommended. Source: [Svelte 5 migration guide, Components are no longer classes](https://svelte.dev/docs/svelte/v5-migration-guide#Components-are-no-longer-classes). Check: tool `svelte-check`
