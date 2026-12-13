# Svelte features

## Files

`*.svelte`, `*.svelte.ts`, `*.svelte.js`

## Basic

- `state-rune` Reactive state with $state. Detect: `\$state\s*(?:<[^>]*>)?\s*\(`
- `derived-rune` Derived state with $derived and $derived.by. Detect: `\$derived(?:\.by)?\s*(?:<[^>]*>)?\s*\(`
- `props-rune` Component props with $props. Detect: `=\s*\$props\(\)`
- `event-attributes` Event attributes such as onclick. Detect: `\son[a-z]+=\{|\{on[a-z]+\}`
- `if-block` The if block. Detect: `\{#if\s`
- `each-block` The each block. Detect: `\{#each\s`
- `bind-input` The bind: directive on form elements. Detect: `\bbind:(?:value|checked|group|files)\b`
- `scoped-style` Scoped styles in a style element. Detect: `^\s*<style(?:\s[^>]*)?>`
- `component-import` Components from imported .svelte files. Detect: `^\s*import\s+[A-Z]\w*\s+from\s+['"][^'"]+\.svelte['"]`
- `script-ts` TypeScript in a script element. Detect: `<script\b[^>]*\blang=["']ts["']`

## Intermediate

- `effect-rune` Effects with $effect. Detect: `\$effect\s*\(`
- `bindable-rune` Bindable props with $bindable. Detect: `\$bindable\s*\(`
- `snippets` Snippets and the render tag. Detect: `\{#snippet\s|\{@render\s`
- `keyed-each` Keyed each blocks. Detect: `\{#each\s.*\sas\s.*\([^)]+\)\s*\}`
- `await-block` The await block. Detect: `\{#await\s`
- `key-block` The key block. Detect: `\{#key\s`
- `class-values` The class attribute with objects or arrays, and the class: directive. Detect: `\sclass=\{\s*[\[{]|\sclass:[\w-]+`
- `style-directive` The style: directive. Detect: `\sstyle:[\w-]+`
- `global-styles` Global styles with :global. Detect: `:global\b`
- `bind-this` References to elements and components with bind:this. Detect: `\bbind:this\b`
- `local-declarations` The const tag and declaration tags in markup. Detect: `\{@const\s|\{(?:const|let)\s+\w+\s*=`
- `context-api` The context API. Detect: `\b(?:createContext|setContext|getContext|hasContext)\s*[<(]`
- `lifecycle` onMount, onDestroy, and tick. Detect: `\b(?:onMount|onDestroy|tick)\s*\(`
- `transitions` Transitions and animations. Detect: `\s(?:transition|in|out|animate):\w`
- `special-elements` Special elements such as svelte:window, svelte:head, and svelte:boundary. Detect: `<svelte:(?:window|document|body|head|element|boundary|options)\b`
- `inspect-rune` Debug output with $inspect. Detect: `\$inspect(?:\.trace)?\s*\(`
- `stores` Stores from svelte/store. Detect: `from\s+['"]svelte/store['"]`
- `svelte-types` The types Snippet, Component, ComponentProps, and the svelte/elements module. Detect: `\b(?:Snippet|ComponentProps|Component)\s*<|from\s+['"]svelte/elements['"]`
- `reactive-class` Classes with $state or $derived fields. Detect: `^\s*(?:(?:private|protected|public|readonly)\s+)*#?\w+\s*(?::\s*[^=]+)?=\s*\$(?:state|derived)\b`

## Advanced

- `state-variants` $state.raw, $state.snapshot, and $state.eager. Detect: `\$state\.(?:raw|snapshot|eager)\b`
- `effect-variants` $effect.pre, $effect.root, $effect.tracking, and $effect.pending. Detect: `\$effect\.(?:pre|root|tracking|pending)\b`
- `untrack` untrack. Detect: `\buntrack\s*\(`
- `html-tag` Raw HTML with the html tag. Detect: `\{@html\s`
- `attachments` Attachments. Detect: `\{@attach\s|\b(?:createAttachmentKey|fromAction)\b`
- `actions` Actions with the use: directive. Detect: `\suse:\w`
- `module-script` The module script. Detect: `<script\b[^>]*\b(?:module\b|context=["']module["'])`
- `generic-props` Generic components with the generics attribute. Detect: `<script\b[^>]*\bgenerics=`
- `function-bindings` Function bindings with a getter and a setter. Detect: `\bbind:\w+=\{\s*\(\)\s*=>`
- `reactive-builtins` Reactive built-in classes and helpers from svelte/reactivity. Detect: `\bSvelte(?:Map|Set|Date|URL|URLSearchParams)\b|from\s+['"]svelte/reactivity(?:/window)?['"]|\bcreateSubscriber\b`
- `await-expressions` Await expressions in components. Detect: `\{\s*await\s`
- `custom-elements` Custom elements and $host. Detect: `\$host\(\)|\bcustomElement\s*[=:]`
