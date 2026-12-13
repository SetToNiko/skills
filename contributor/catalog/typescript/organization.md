# TypeScript organization

## Modules and namespaces

- `modules-over-namespaces` Use ES modules, not namespaces, to organize the code. Exception: ambient declarations with `declare namespace` or `declare global`. Level: recommended. Source: [Modules, TypeScript namespaces](https://www.typescriptlang.org/docs/handbook/2/modules.html#typescript-namespaces). Check: violation `^\s*(export\s+)?namespace\s+[A-Za-z_$]`
- `no-module-keyword-namespace` Do not use the keyword `module` to declare a namespace. TypeScript 6.0 deprecates this syntax. Exception: the ambient form `declare module "some-module"` stays correct. Level: required. Source: [Announcing TypeScript 6.0, Deprecated: legacy module syntax for namespaces](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#deprecated-legacy-module-syntax-for-namespaces). Check: violation `^\s*(export\s+)?(declare\s+)?module\s+[A-Za-z_$][\w$.]*\s*\{`
- `no-needless-namespace` Do not put all the exports of a module into one top-level namespace. The module file is already a logical group. Level: recommended. Source: [Namespaces and Modules, Needless Namespacing](https://www.typescriptlang.org/docs/handbook/namespaces-and-modules.html#needless-namespacing). Check: review
- `import-not-reference` Use an `import` statement to refer to a module file, not `/// <reference path>`. Exception: a reference to a declaration file (`.d.ts`) with ambient declarations. Level: required. Source: [Namespaces and Modules, /// reference-ing a module](https://www.typescriptlang.org/docs/handbook/namespaces-and-modules.html#-reference-ing-a-module). Check: violation `^\s*///\s*<reference\s+path="[^"]*([^d]|[^.]d)\.[cm]?[jt]sx?"`
- `empty-export-for-module` To make a file without imports or exports into a module, add the line `export {};`. Level: recommended. Source: [Modules, Non-modules](https://www.typescriptlang.org/docs/handbook/2/modules.html#non-modules). Check: review

## Imports and exports

- `type-only-imports` When `isolatedModules` or `verbatimModuleSyntax` is on, mark each import and re-export of a type with `type`, for example `import type { A } from "a"` or `import { b, type C } from "bc"`. Level: required. Source: [TSConfig Reference, verbatimModuleSyntax](https://www.typescriptlang.org/tsconfig/#verbatimModuleSyntax). Check: tool `tsc --noEmit`
- `import-attributes-with` Write import attributes with `with`, not with `assert`. TypeScript 6.0 gives an error for `assert`. Level: required. Source: [Announcing TypeScript 6.0, Deprecated: asserts keyword on imports](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#deprecated-asserts-keyword-on-imports). Check: violation `^\s*(import|export)\b.*\bfrom\s+["'][^"']+["']\s+assert\s*\{`
- `import-path-casing` Write each import path with the same letter case as the file name on the disk. Level: required. Source: [TSConfig Reference, forceConsistentCasingInFileNames](https://www.typescriptlang.org/tsconfig/#forceConsistentCasingInFileNames). Check: tool `tsc --noEmit`

## Declaration files

- `no-default-lib-directive` Do not use the directive `/// <reference no-default-lib="true"/>`. TypeScript 6.0 does not support it. Use `--noLib` or `--libReplacement`. Level: required. Source: [Announcing TypeScript 6.0, Deprecated: no-default-lib directives](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#deprecated-no-default-lib-directives). Check: violation `^\s*///\s*<reference\s+no-default-lib`
- `no-ambient-const-enum-publish` Do not publish ambient `const enum` declarations in `.d.ts` files. Use `preserveConstEnums` and remove `const` from the published `.d.ts` files, or do not use `const enum`. Exception: a project can inline its own `const enum` values. Level: recommended. Source: [Enums, Const enum pitfalls](https://www.typescriptlang.org/docs/handbook/enums.html#const-enum-pitfalls). Check: review
