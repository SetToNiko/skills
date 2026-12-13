# Svelte practices

## State

- `state-only-reactive` Use `$state` only for a variable that must update an `$effect`, a `$derived`, or a template expression. Use a normal variable for all other values. Level: recommended. Source: [Best practices, $state](https://svelte.dev/docs/svelte/best-practices#$state). Check: review
- `state-raw-large` Use `$state.raw` for a large object or array that you only reassign and do not change, such as an API response. Level: recommended. Source: [Best practices, $state](https://svelte.dev/docs/svelte/best-practices#$state). Check: review
- `state-raw-reassign` Reassign a `$state.raw` value to update it. A change to a property or a `push` has no effect. Level: required. Source: [$state, $state.raw](https://svelte.dev/docs/svelte/$state#$state.raw). Check: review
- `method-handler-this` Do not give a class method directly as an event handler, such as `onclick={todo.reset}`, because `this` is then the element. Use an inline function, or write the method as an arrow function in the class. Level: required. Source: [$state, Classes](https://svelte.dev/docs/svelte/$state#Classes). Check: review
- `state-functions` To give the current value of state to a function, give a function or a getter, not the value. Level: recommended. Source: [$state, Passing state into functions](https://svelte.dev/docs/svelte/$state#Passing-state-into-functions). Check: review

## Derived state

- `derived-not-effect` Use `$derived` to calculate a value from state. Do not set state in an `$effect` for this. Level: recommended. Source: [Best practices, $derived](https://svelte.dev/docs/svelte/best-practices#$derived). Check: violation `\$effect(?:\.pre)?\(\s*\(\)\s*=>\s*\{?\s*[\w.]+\s*=[^=>]`
- `derived-by-function` Give `$derived` an expression, not a function. For a function, use `$derived.by`. Level: required. Source: [Best practices, $derived](https://svelte.dev/docs/svelte/best-practices#$derived). Check: violation `\$derived\s*(?:<[^>]*>)?\(\s*(?:async\s+)?(?:\([^()]*\)|\w+)\s*=>`
- `derived-no-side-effects` Do not write side effects in a `$derived` expression. Level: recommended. Source: [$derived](https://svelte.dev/docs/svelte/$derived). Check: review
- `derived-from-props` Treat props as values that can change. Use `$derived` for a value that depends on a prop. Level: recommended. Source: [Best practices, $props](https://svelte.dev/docs/svelte/best-practices#$props). Check: review

## Effects

- `effect-last-resort` Use `$effect` only as an escape hatch, and do not update state in an effect. Use `{@attach}` to sync with an external library, an event handler or a function binding for user actions, `$inspect` for debug output, and `createSubscriber` for external sources. Level: recommended. Source: [Best practices, $effect](https://svelte.dev/docs/svelte/best-practices#$effect), [$effect, When not to use $effect](https://svelte.dev/docs/svelte/$effect#When-not-to-use-$effect). Check: review
- `effect-no-browser-check` Never put the body of an effect in `if (browser) {...}` or a similar condition, because effects do not run on the server. Level: required. Source: [Best practices, $effect](https://svelte.dev/docs/svelte/best-practices#$effect). Check: review
- `effect-no-log` Use `$inspect` to log values for debugging, not an `$effect`. Level: recommended. Source: [Best practices, $effect](https://svelte.dev/docs/svelte/best-practices#$effect). Check: violation `\$effect(?:\.pre)?\(\s*\(\)\s*=>\s*\{?\s*console\.(?:log|debug)\(`
- `effect-untrack-loop` When an effect must update `$state` that it also reads, use `untrack` to stop the loop. Level: recommended. Source: [$effect, When not to use $effect](https://svelte.dev/docs/svelte/$effect#When-not-to-use-$effect). Check: review

## Props

- `props-no-mutate` Do not change a prop. Use a callback prop, or use `$bindable` when the parent and the child must share the object. Level: recommended. Source: [$props, Updating props](https://svelte.dev/docs/svelte/$props#Updating-props). Check: review
- `props-types` Give types to the props. Type snippet props with the `Snippet` interface from `svelte`. Level: recommended. Source: [$props, Type safety](https://svelte.dev/docs/svelte/$props#Type-safety). Check: review
- `no-children-prop` Do not give a component a prop with the name `children`. Svelte uses this name for the content between the component tags. Level: recommended. Source: [{#snippet ...}, Implicit children snippet](https://svelte.dev/docs/svelte/snippet#Passing-snippets-to-components-Implicit-children-snippet). Check: review

## Each and key blocks

- `each-keyed` Use keyed each blocks. The key must identify each item. Strings and numbers are the recommended keys. Exception: an each block without an item, such as `{#each { length: 3 }}`. Level: recommended. Source: [Best practices, Each blocks](https://svelte.dev/docs/svelte/best-practices#Each-blocks), [{#each ...}, Keyed each blocks](https://svelte.dev/docs/svelte/each#Keyed-each-blocks). Check: violation `\{#each\s+[^}()]*\sas\s+\w+\s*(?:,\s*\w+\s*)?\}`
- `each-key-not-index` Do not use the index as the key of an each block. Level: required. Source: [Best practices, Each blocks](https://svelte.dev/docs/svelte/best-practices#Each-blocks). Check: violation `,\s*(?:i|idx|index)\s*\(\s*(?:i|idx|index)\s*\)\s*\}`
- `each-no-destructure-mutate` Do not destructure the item of an each block when you change the item, for example with `bind:value={item.count}`. Level: recommended. Source: [Best practices, Each blocks](https://svelte.dev/docs/svelte/best-practices#Each-blocks). Check: review
- `key-block-sparingly` Use the `{#key}` block sparingly, because it removes and makes again all of its content. To run script code again in a child component, use `$derived`. Level: recommended. Source: [Best practices, #key block](https://svelte.dev/docs/svelte/best-practices#key-block). Check: review

## Raw HTML

- `html-sanitize` Never render content that is not sanitized with `{@html}`. Escape the string, or use only values that you control. Level: required. Source: [{@html ...}](https://svelte.dev/docs/svelte/@html). Check: review

## Styles

- `css-custom-properties` To use a JavaScript value in CSS, set a CSS custom property with the `style:` directive, such as `style:--columns={columns}`. Level: recommended. Source: [Best practices, Using JavaScript variables in CSS](https://svelte.dev/docs/svelte/best-practices#Using-JavaScript-variables-in-CSS). Check: review
- `child-styles` To style a child component, give it CSS custom properties. Use `:global` only when this is not possible, for example for a component from a library. Level: recommended. Source: [Best practices, Styling child components](https://svelte.dev/docs/svelte/best-practices#Styling-child-components). Check: review

## Context

- `create-context` Use `createContext` in place of `setContext` and `getContext`, because it gives type safety. Exception: Svelte older than 5.40. Level: recommended. Source: [Best practices, Context](https://svelte.dev/docs/svelte/best-practices#Context). Check: violation `\b(?:setContext|getContext)\s*(?:<[^>]*>)?\(`
- `context-no-reassign` Update the properties of state in context. Do not reassign the state, because this breaks the link. Level: required. Source: [Context, Using context with state](https://svelte.dev/docs/svelte/context#Using-context-with-state). Check: review

## Events

- `window-events` Use `<svelte:window>` and `<svelte:document>` for listeners on `window` and `document`. Do not use `onMount` or `$effect` for them. Level: recommended. Source: [Best practices, Events](https://svelte.dev/docs/svelte/best-practices#Events). Check: violation `\b(?:window|document)\.addEventListener\(`
- `events-on-function` Use the `on` function from `svelte/events` in place of `addEventListener`, so that the order of the delegated handlers stays correct. Level: recommended. Source: [Basic markup, Event delegation](https://svelte.dev/docs/svelte/basic-markup#Events-Event-delegation). Check: review

## Lifecycle

- `bind-this-timing` Read a `bind:this` value in an effect or an event handler, not during the initialization of the component. Level: recommended. Source: [bind:, bind:this](https://svelte.dev/docs/svelte/bind#bind:this). Check: review
- `onmount-sync-cleanup` To return a cleanup function from `onMount`, give `onMount` a synchronous function. An `async` function always returns a Promise. Level: required. Source: [Lifecycle hooks, onMount](https://svelte.dev/docs/svelte/lifecycle-hooks#onMount). Check: review


## Transitions

- `reduced-motion` Use `prefersReducedMotion` to change or disable a transition for users who ask for reduced motion. A CSS `prefers-reduced-motion` rule has no effect on Svelte transitions. Level: recommended. Source: [transition:, Accessibility](https://svelte.dev/docs/svelte/transition#Accessibility). Check: review

## TypeScript

- `ts-type-only` In `<script lang="ts">`, use only the TypeScript features that have no output, such as types and interfaces. Do not use enums or constructor parameter properties. Exception: a project with a script preprocessor, such as `vitePreprocess({ script: true })`. Level: required. Source: [TypeScript, script lang="ts"](https://svelte.dev/docs/svelte/typescript#script-lang-ts). Check: tool `svelte-check`
- `ts-config` Set `target` to `ES2015` or higher, and set `verbatimModuleSyntax` and `isolatedModules` to `true` in `tsconfig.json`. Level: required. Source: [TypeScript, tsconfig.json settings](https://svelte.dev/docs/svelte/typescript#tsconfig.json-settings). Check: review

## Async

- `async-experimental` Enable the `experimental.async` option before you use `await` expressions in components. Level: required. Source: [Best practices, Async Svelte](https://svelte.dev/docs/svelte/best-practices#Async-Svelte). Check: review
