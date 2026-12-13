# TypeScript practices

## Compiler options

- `strict-on` Turn on the strictness checks (`"strict": true`) in a new codebase. TypeScript 6.0 sets `strict` to `true` by default. Do not set it to `false`. Exception: a project that migrates from JavaScript can turn on the checks one at a time. Level: required. Source: [The Basics, Strictness](https://www.typescriptlang.org/docs/handbook/2/basic-types.html#strictness). Check: review
- `no-implicit-any` Do not let TypeScript use `any` as the type of a value that has no annotation (`noImplicitAny`). Level: required. Source: [Everyday Types, noImplicitAny](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#noimplicitany). Check: tool `tsc --noEmit`
- `strict-null-checks` Turn on `strictNullChecks`, and test a value for `null` or `undefined` before you use its methods or properties. Level: required. Source: [Everyday Types, strictNullChecks on](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#strictnullchecks-on). Check: tool `tsc --noEmit`
- `no-deprecated-options` Remove the compiler options that TypeScript 6.0 deprecates: `baseUrl`, `target: es5`, `downlevelIteration`, `moduleResolution` `node`, `node10`, and `classic`, `module` `amd`, `umd`, and `system`, `outFile`, `alwaysStrict: false`, and `esModuleInterop: false`. TypeScript 7.0 removes them. Exception: `"ignoreDeprecations": "6.0"` stops the errors in 6.0 only. Level: required. Source: [Announcing TypeScript 6.0, Preparing for TypeScript 7.0](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#preparing-for-typescript-70). Check: tool `tsc --noEmit`
- `explicit-types-array` Set the option `types` to an explicit array of the type packages that the project uses. TypeScript 6.0 sets it to `[]` by default. Level: recommended. Source: [Announcing TypeScript 6.0, types now defaults to []](https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/#types-now-defaults-to). Check: review
- `type-check-separately` A bundler such as Vite only removes the types and does not check them. Run `tsc` to check the types. Level: recommended. Source: [Integrating with Build Tools, Vite](https://www.typescriptlang.org/docs/handbook/integrating-with-build-tools.html#vite). Check: review

## Types

- `no-any` Do not use `any` as a type. Use `unknown` for a value of an unknown type, or for a value that the code only passes on. Exception: a project that migrates from JavaScript to TypeScript. Level: required. Source: [Do's and Don'ts, any](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#any). Check: violation `(\w[?!]?:|\bas|[<|&,]|=>)\s*any\s*([;,)>|&=\]]|\[\]|$)`
- `function-type` Do not use the type `Function` for a function that the code does not call. Use `() => void`. Level: recommended. Source: [More on Functions, Function](https://www.typescriptlang.org/docs/handbook/2/functions.html#function). Check: violation `(\w[?!]?:|\bas|[<|&])\s*Function\s*([;,)>|&=\]]|\[\]|$)`
- `no-unused-type-parameter` Never declare a generic type that does not use its type parameter. Level: required. Source: [Do's and Don'ts, Generics](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#generics). Check: review
- `discriminated-unions` Give each member of a union a literal `kind` property (a discriminated union), and do not use optional properties with `!` assertions. Level: recommended. Source: [Narrowing, Discriminated unions](https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions). Check: review
- `exhaustive-switch` In a `switch` on a union, assign the value to a variable of type `never` in the `default` branch. Then the compiler shows an error when the union gets a new member. Level: recommended. Source: [Narrowing, Exhaustiveness checking](https://www.typescriptlang.org/docs/handbook/2/narrowing.html#exhaustiveness-checking). Check: review
- `truthiness-primitives` Do not use a truthiness check to narrow a primitive value. The check also removes the empty string and `0`. Level: recommended. Source: [Narrowing, Truthiness narrowing](https://www.typescriptlang.org/docs/handbook/2/narrowing.html#truthiness-narrowing). Check: review
- `non-null-assertion` Use the operator `!` only when you know that the value cannot be `null` or `undefined`. The operator does not change the runtime behavior. Level: recommended. Source: [Everyday Types, Non-null Assertion Operator](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#non-null-assertion-operator-postfix-). Check: review
- `type-assertion-no-runtime-check` A type assertion has no runtime check. Use an assertion only when you know more about the type than the compiler. Exception: for a complex coercion that the compiler does not allow, assert to `unknown` first, then to the type. Level: recommended. Source: [Everyday Types, Type Assertions](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#type-assertions). Check: review

## Functions and callbacks

- `callback-return-void` Use the return type `void`, not `any`, for a callback when the code ignores its return value. Level: required. Source: [Do's and Don'ts, Return Types of Callbacks](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#return-types-of-callbacks). Check: violation `\)\s*=>\s*any\s*([;,)>|&=\]]|$)`
- `callback-no-optional-params` Never write an optional parameter in the type of a callback, unless the code calls the callback without that argument. Level: required. Source: [More on Functions, Optional Parameters in Callbacks](https://www.typescriptlang.org/docs/handbook/2/functions.html#optional-parameters-in-callbacks). Check: review
- `generic-push-down` Use the type parameter itself, not a constraint on it, when possible. Level: recommended. Source: [More on Functions, Push Type Parameters Down](https://www.typescriptlang.org/docs/handbook/2/functions.html#push-type-parameters-down). Check: review
- `generic-fewer-params` Always use as few type parameters as possible. Level: required. Source: [More on Functions, Use Fewer Type Parameters](https://www.typescriptlang.org/docs/handbook/2/functions.html#use-fewer-type-parameters). Check: review
- `generic-appear-twice` If a type parameter is in only one location, you possibly do not need it. Level: recommended. Source: [More on Functions, Type Parameters Should Appear Twice](https://www.typescriptlang.org/docs/handbook/2/functions.html#type-parameters-should-appear-twice). Check: review

## Overloads

- `overload-union-types` Use one signature with union types, not overloads that differ by the type of one parameter. Exception: overloads with different return types. Level: recommended. Source: [Do's and Don'ts, Use Union Types](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#use-union-types). Check: review
- `overload-optional-params` Use optional parameters, not overloads that differ only in the trailing parameters. Exception: overloads with different return types. Level: recommended. Source: [Do's and Don'ts, Use Optional Parameters](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#use-optional-parameters). Check: review
- `overload-order` Put the more specific overloads before the more general overloads. Level: required. Source: [Do's and Don'ts, Ordering](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#ordering). Check: review
- `overload-callback-arity` Do not write overloads that differ only in the number of callback parameters. Write one overload with the maximum number. Level: required. Source: [Do's and Don'ts, Overloads and Callbacks](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#overloads-and-callbacks). Check: review

## Enums

- `as-const-over-enum` Consider an object with `as const` in place of an `enum`. This keeps the code near to JavaScript. Level: recommended. Source: [Enums, Objects vs Enums](https://www.typescriptlang.org/docs/handbook/enums.html#objects-vs-enums). Check: review
- `no-heterogeneous-enum` Do not mix string members and number members in one enum. Exception: code that uses the runtime behavior of JavaScript on purpose. Level: recommended. Source: [Enums, Heterogeneous enums](https://www.typescriptlang.org/docs/handbook/enums.html#heterogeneous-enums). Check: review

## Classes

- `field-initialization` Initialize each class field in the constructor. Use the definite assignment operator `!` only when other code initializes the field, for example an external library. Level: required. Source: [Classes, strictPropertyInitialization](https://www.typescriptlang.org/docs/handbook/2/classes.html#--strictpropertyinitialization). Check: tool `tsc --noEmit`
- `hard-private` If you must protect values from malicious code, use JavaScript private fields (`#name`), closures, or WeakMaps. TypeScript `private` is only checked at compile time. Level: recommended. Source: [Classes, Caveats](https://www.typescriptlang.org/docs/handbook/2/classes.html#caveats). Check: review
- `derived-class-contract` A derived class must obey the contract of its base class. Level: required. Source: [Classes, Overriding Methods](https://www.typescriptlang.org/docs/handbook/2/classes.html#overriding-methods). Check: review

## Errors

- `catch-unknown` Narrow the variable of a `catch` clause before you use it. Its type is `unknown` (`useUnknownInCatchVariables`). Level: required. Source: [TSConfig Reference, useUnknownInCatchVariables](https://www.typescriptlang.org/tsconfig/#useUnknownInCatchVariables). Check: tool `tsc --noEmit`
