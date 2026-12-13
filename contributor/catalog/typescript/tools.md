# TypeScript tools

## Build

- `tsc` TypeScript compiler (tsc). Status: official. Use: checks the types and emits JavaScript and declaration files. With `--noEmit`, it only checks the types. Command: `tsc --noEmit`. Config: `tsconfig.json`. Checks: promise-return-type, type-only-imports, import-path-casing, no-implicit-any, strict-null-checks, no-deprecated-options, field-initialization, catch-unknown. Source: [tsc CLI Options](https://www.typescriptlang.org/docs/handbook/compiler-options.html)
- `typescript-native-preview` TypeScript 7.0 native previews. Status: official. Use: the native port of the compiler, for a test before the update to TypeScript 7.0. Command: none. Config: `tsconfig.json`. Checks: none. Source: [Announcing TypeScript 6.0, What's Next](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#whats-next)
- `vite` Vite. Status: documented. Use: imports `.ts` files and removes the types, but does not check them. Command: none. Config: `vite.config.ts`. Checks: none. Source: [Integrating with Build Tools, Vite](https://www.typescriptlang.org/docs/handbook/integrating-with-build-tools.html#vite)
- `deno-runtime` Deno. Status: documented. Use: a TypeScript runtime that runs `.ts` files directly. `deno check` checks the types. Command: `deno check`. Config: `deno.json`. Checks: none. Source: [Modules, Theory](https://www.typescriptlang.org/docs/handbook/modules/theory.html)

## Format

- `tsserver-format` TypeScript language server (tsserver) formatting. Status: official. Use: formats code in editors that use the language server, for example VS Code. Command: none. Config: the editor settings. Checks: none. Source: [Standalone Server (tsserver)](https://github.com/microsoft/TypeScript/wiki/Standalone-Server-%28tsserver%29)
- `prettier` Prettier. Status: community. Use: formats TypeScript, JavaScript, and many other file types. Command: `prettier --check .`. Config: `.prettierrc`. Checks: none. Source: [Prettier](https://prettier.io/docs/)
- `biome-format` Biome formatter. Status: community. Use: formats TypeScript and JavaScript, with output that is compatible with Prettier. Command: `biome format .`. Config: `biome.json`. Checks: none. Source: [Biome formatter](https://biomejs.dev/formatter/)
- `deno-fmt` deno fmt. Status: community. Use: the formatter of Deno for TypeScript and JavaScript. Command: `deno fmt --check`. Config: `deno.json`. Checks: none. Source: [Deno, Linting and formatting](https://docs.deno.com/runtime/fundamentals/linting_and_formatting/)

## Lint

- `typescript-eslint` ESLint with typescript-eslint. Status: community. Use: lint rules for TypeScript, also rules that use the type information. Command: `eslint .`. Config: `eslint.config.js`. Checks: none. Source: [typescript-eslint](https://typescript-eslint.io/)
- `biome-lint` Biome linter. Status: community. Use: lint rules for TypeScript and JavaScript. Command: `biome lint .`. Config: `biome.json`. Checks: none. Source: [Biome linter](https://biomejs.dev/linter/)
- `deno-lint` deno lint. Status: community. Use: the linter of Deno, with a recommended rule set. Command: `deno lint`. Config: `deno.json`. Checks: none. Source: [Deno, Linting and formatting](https://docs.deno.com/runtime/fundamentals/linting_and_formatting/)
- `eslint-plugin-tsdoc` eslint-plugin-tsdoc. Status: community. Use: checks the syntax of TSDoc comments. Command: none. Config: `eslint.config.js`. Checks: tsdoc-param-hyphen. Source: [TSDoc](https://tsdoc.org/)

## Docs

- `tsserver-jsdoc` TypeScript language server (tsserver) JSDoc support. Status: official. Use: shows JSDoc comments in hovers and completion lists, and shows `@deprecated` names as a suggestion diagnostic. Command: none. Config: none. Checks: none. Source: [JSDoc Reference, @deprecated](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html#deprecated)

## Debug

- `tsc-source-maps` tsc source maps. Status: official. Use: emits source map files, so that a debugger shows the TypeScript source. Command: `tsc --sourceMap`. Config: `tsconfig.json`. Checks: none. Source: [TSConfig Reference, sourceMap](https://www.typescriptlang.org/tsconfig/#sourceMap)
- `tsc-stable-type-ordering` tsc --stableTypeOrdering. Status: official. Use: makes the type order of 6.0 the same as in 7.0, to find the differences between the two versions. It can make the type check up to 25% slower. Command: `tsc --noEmit --stableTypeOrdering`. Config: none. Checks: none. Source: [Announcing TypeScript 6.0, The --stableTypeOrdering Flag](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#the---stabletypeordering-flag)
- `tsc-trace` tsc performance diagnostics. Status: official. Use: shows the time of each compiler phase, and writes a trace of the type check. Command: `tsc --extendedDiagnostics --generateTrace <dir>`. Config: none. Checks: none. Source: [Performance](https://github.com/microsoft/TypeScript/wiki/Performance)
