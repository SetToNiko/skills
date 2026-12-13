# TypeScript style

The TypeScript team does not publish rules for naming, indentation, or whitespace. The formatter of the project sets these rules (`tools.md`, section "Format").

## Type names

- `primitive-type-names` Never use the types `Number`, `String`, `Boolean`, or `Symbol`. Use `number`, `string`, `boolean`, and `symbol`. Level: required. Source: [Do's and Don'ts, Number, String, Boolean, Symbol and Object](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#number-string-boolean-symbol-and-object). Check: violation `(\w[?!]?:|\bas|[<|&])\s*(Number|String|Boolean|Symbol)\s*([;,)>|&=\]]|\[\]|$)`
- `object-type-name` Never use the type `Object`. Use the non-primitive type `object`. Level: required. Source: [Do's and Don'ts, Number, String, Boolean, Symbol and Object](https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#number-string-boolean-symbol-and-object). Check: violation `(\w[?!]?:|\bas|[<|&])\s*Object\s*([;,)>|&=\]]|\[\]|$)`

## Type annotations

- `fewer-annotations` Write fewer type annotations on variables, and let TypeScript infer the types where it can. Level: recommended. Source: [Everyday Types, Type Annotations on Variables](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#type-annotations-on-variables). Check: review
- `promise-return-type` When you write the return type of a function that returns a promise, use the type `Promise`. Level: required. Source: [Everyday Types, Functions Which Return Promises](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#functions-which-return-promises). Check: tool `tsc --noEmit`
- `interface-first` Use `interface` for object types until you need a feature of `type`. Exception: the choice is free in most cases, and the compiler tells you when it needs the other kind of declaration. Level: recommended. Source: [Everyday Types, Differences Between Type Aliases and Interfaces](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#differences-between-type-aliases-and-interfaces). Check: review

## Doc comments

- `jsdoc-no-types-in-ts` In TypeScript files, do not write types in JSDoc tags, such as `@param {string}`. TypeScript reads only the documentation tags in TypeScript files. Level: recommended. Source: [JSDoc Reference, Supported JSDoc](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html#supported-jsdoc). Check: violation `^\s*(/\*\*|\*)\s*@(param|arg|argument|returns?|type|typedef)\s+\{`
- `jsdoc-deprecated` Mark a deprecated function, method, or property with a `/** @deprecated */` comment. Level: recommended. Source: [JSDoc Reference, @deprecated](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html#deprecated). Check: review
- `jsdoc-deprecated-alternative` After `@deprecated`, write a sentence that gives the recommended alternative. Level: recommended. Source: [TSDoc, @deprecated](https://tsdoc.org/pages/tags/deprecated/). Check: review
- `jsdoc-see-link` Use `@see` to refer to other names in the program, and `{@link}` to refer to a name inside the text of other tags. Level: recommended. Source: [JSDoc Reference, @link](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html#link). Check: review
- `tsdoc-param-hyphen` Write `@param`, then the parameter name, then a hyphen, then the description. Level: recommended. Source: [TSDoc, @param](https://tsdoc.org/pages/tags/param/). Check: violation `^\s*(/\*\*|\*)\s*@param\s+[A-Za-z_$][\w$]*\s+[^-\s]`
