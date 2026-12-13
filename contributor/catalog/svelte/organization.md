# Svelte organization

## Component files

- `one-style-element` A component has only one top-level `<style>` element. A `<style>` element in a block or an element gets no scope and no processing. Level: required. Source: [Nested style elements](https://svelte.dev/docs/svelte/nested-style-elements). Check: review
- `module-script-shared` Use `<script module>` rarely. Its code runs one time when the module loads, not one time for each component instance. Level: recommended. Source: [.svelte files, script module](https://svelte.dev/docs/svelte/svelte-files#script-module). Check: review
- `export-snippets` Export a snippet from `<script module>` only when it does not refer to declarations in the instance `<script>`. Level: required. Source: [{#snippet ...}, Exporting snippets](https://svelte.dev/docs/svelte/snippet#Exporting-snippets). Check: tool `svelte-check`

## Reactive modules

- `runes-module-name` Put runes outside of components only in files with the name `*.svelte.ts` or `*.svelte.js`. Level: required. Source: [.svelte.js and .svelte.ts files](https://svelte.dev/docs/svelte/svelte-js-files). Check: review
- `no-export-reassigned` Do not export state that the module reassigns. Export an object that you change, or export functions that read and write the state. Level: required. Source: [$state, Passing state across modules](https://svelte.dev/docs/svelte/$state#Passing-state-across-modules). Check: violation `^\s*export\s+let\s+\w+\s*(?::[^=]+)?=\s*\$(?:state|derived)\b`
- `context-not-module` Consider context in place of state in a shared module. Context gives the state only to the part of the app that needs it. Also, during server-side rendering, the state cannot go from one user to a different user. Level: recommended. Source: [Best practices, Context](https://svelte.dev/docs/svelte/best-practices#Context). Check: review
- `classes-not-stores` Use classes with `$state` fields to share reactivity between components, not stores. Exception: complex asynchronous data streams, manual control of updates, and RxJS code. Level: recommended. Source: [Best practices, Avoid legacy features](https://svelte.dev/docs/svelte/best-practices#Avoid-legacy-features), [Stores, When to use stores](https://svelte.dev/docs/svelte/stores#When-to-use-stores). Check: review

## Tests

- `test-file-runes` Give a test file that uses runes a name that contains `.svelte`, such as `multiplier.svelte.test.js`. Level: required. Source: [Testing, Using runes inside your test files](https://svelte.dev/docs/svelte/testing#Unit-and-component-tests-with-Vitest-Using-runes-inside-your-test-files). Check: review
- `test-logic-apart` Before you write a component test, think about whether to move the logic out of the component and test it alone. Level: recommended. Source: [Testing, Component testing](https://svelte.dev/docs/svelte/testing#Unit-and-component-tests-with-Vitest-Component-testing). Check: review
- `test-wrapper` For a component test with two-way bindings, context, or snippet props, make a wrapper component for the test. Level: recommended. Source: [Testing, Component testing](https://svelte.dev/docs/svelte/testing#Unit-and-component-tests-with-Vitest-Component-testing). Check: review
- `test-effect-root` Put a test of code with effects in `$effect.root`. Level: required. Source: [Testing, Using runes inside your test files](https://svelte.dev/docs/svelte/testing#Unit-and-component-tests-with-Vitest-Using-runes-inside-your-test-files). Check: review
