# TypeScript

- **Kind:** language
- **Applies when:** files `*.ts`, `*.tsx`, `*.mts`, `*.cts`
- **Builds on:** none
- **Version:** TypeScript 6.0 (docs read on 2026-12-10)
- **Sources:** [Handbook](https://www.typescriptlang.org/docs/handbook/), [Do's and Don'ts](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html), [Everyday Types](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html), [Functions](https://www.typescriptlang.org/docs/handbook/2/functions.html), [Narrowing](https://www.typescriptlang.org/docs/handbook/2/narrowing.html), [Classes](https://www.typescriptlang.org/docs/handbook/2/classes.html), [Modules](https://www.typescriptlang.org/docs/handbook/2/modules.html), [Namespaces and Modules](https://www.typescriptlang.org/docs/handbook/namespaces-and-modules.html), [Enums](https://www.typescriptlang.org/docs/handbook/enums.html), [JSDoc Reference](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html), [TSConfig Reference](https://www.typescriptlang.org/tsconfig/), [TypeScript 6.0](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/), [TSDoc](https://tsdoc.org/)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | Language features in three tiers, with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | Type names, type annotations, JSDoc and TSDoc comments | You write code, or you review code |
| `organization.md` | Modules, namespaces, imports, declaration files | You add files, or you review the structure |
| `tools.md` | tsc, the language server, Vite, Deno, formatters, linters | You set up or check the tools of a project |
| `practices.md` | Compiler options, types, functions, overloads, enums, classes, errors | You write code, or you review code |

Microsoft does not publish a full style guide for TypeScript. The facets contain only the rules that the official pages state. The handbook does not name a linter or a formatter. Thus Prettier, Biome, ESLint with typescript-eslint, and the Deno linter and formatter have the status `community`.
