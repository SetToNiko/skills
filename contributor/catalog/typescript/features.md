# TypeScript features

## Files

`*.ts`, `*.tsx`, `*.mts`, `*.cts`

## Basic

- `let-const` let and const. Detect: `\b(let|const)\s+\w+`
- `functions` Function declarations and arrow functions. Detect: `\bfunction\s+\w+|=>`
- `type-annotations` Type annotations on variables and parameters. Detect: `\w+\s*:\s*(string|number|boolean|void)\b`
- `interfaces` Interfaces. Detect: `\binterface\s+\w+`
- `type-alias` Type aliases. Detect: `\btype\s+\w+\s*(<[^>]*>)?\s*=`
- `arrays-objects` Arrays and object literals with types. Detect: `\w+\[\]|Array<`
- `modules` ES modules: import and export. Detect: `^\s*(import|export)\s`
- `control-flow` if, switch, for, and while. Detect: `\b(switch|for|while)\s*\(`
- `template-literals` Template literals. Detect: `\x60[^\x60]*\$\{`
- `classes` Classes. Detect: `\bclass\s+\w+`
- `optional-props` Optional properties and parameters. Detect: `\w\?\s*:`

## Intermediate

- `union-literal` Union and literal types. Detect: `:\s*['"][^'"]+['"]\s*\||\btype\s+\w+\s*=\s*['"]`
- `generics` Generic functions, classes, and types. Detect: `\b(function|class|interface|type)\s+\w+\s*<\w`
- `narrowing` Type narrowing with typeof, instanceof, and in. Detect: `typeof\s+\w+\s*===|\binstanceof\b`
- `async-await` async functions and await. Detect: `\basync\b|\bawait\b`
- `promises` Promises. Detect: `\bPromise(<|\.)|\.then\(`
- `optional-chaining` Optional chaining and nullish coalescing. Detect: `\?\.|\?\?`
- `destructuring-spread` Destructuring and spread. Detect: `\.\.\.\w|(const|let)\s*[\[{]`
- `enums` Enums. Detect: `\benum\s+\w+`
- `utility-types` Utility types: Partial, Pick, Omit, Record. Detect: `\b(Partial|Required|Readonly|Pick|Omit|Record|ReturnType|Parameters|Awaited)<`
- `access-modifiers` Access modifiers and readonly. Detect: `\b(private|protected|public|readonly)\s+\w`
- `type-assertions` Type assertions with as and the non-null operator. Detect: `\bas\s+[A-Z]\w*|\w!\.`
- `abstract-classes` Abstract classes. Detect: `\babstract\s+class\b`
- `tuples` Tuple types. Detect: `:\s*\[\s*\w+\s*,\s*\w+\s*\]`

## Advanced

- `conditional-types` Conditional types. Detect: `\bextends\s+[^?{]+\?\s*[^:]+:`
- `infer` infer in conditional types. Detect: `\binfer\s+\w`
- `mapped-types` Mapped types. Detect: `\[\s*\w+\s+in\s+keyof\b|\[\s*\w+\s+in\s+\w`
- `template-literal-types` Template literal types. Detect: `type\s+\w+\s*=\s*\x60`
- `keyof-typeof` keyof and typeof in type positions. Detect: `\bkeyof\s+(typeof\s+)?\w`
- `type-guards` User-defined type guards and assertion functions. Detect: `\)\s*:\s*\w+\s+is\s+\w|\basserts\s+\w`
- `decorators` Decorators. Detect: `^\s*@\w+(\(|$)`
- `declaration-merging` Ambient declarations, namespaces, and module augmentation. Detect: `\bdeclare\s+(module|global|namespace)\b|\bnamespace\s+\w+`
- `overloads` Function overloads. Detect: `^\s*(export\s+)?function\s+\w+\(.*\)\s*:\s*[^{]+;\s*$`
- `satisfies` The satisfies operator. Detect: `\bsatisfies\s+\w`
- `const-assertions` const assertions. Detect: `\bas\s+const\b`
- `generators` Generators and async iterators. Detect: `function\s*\*|\byield\b|for\s+await\b`
- `symbols-proxies` Symbols, Proxy, and Reflect. Detect: `\b(Symbol\(|Symbol\.\w|new\s+Proxy|Reflect\.)`
