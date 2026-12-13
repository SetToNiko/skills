# JavaScript style

JavaScript has no official style guide from TC39. These rules come from the MDN guidelines for JavaScript code examples. MDN writes them for its own examples, so a project can replace them in its project notes.

## Formatting

- `format-prettier` Format the code with Prettier, and also obey the other rules of this file. Level: recommended. Source: [MDN JS code examples, Choosing a format](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#choosing_a_format). Check: tool `npx prettier . --check`
- `braces-always` Always use braces with control flow statements and loops, also for a single statement. Level: required. Source: [MDN JS code examples, Use braces with control flow statements and loops](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#use_braces_with_control_flow_statements_and_loops). Check: violation `^\s*(\}\s*)?(if|for|while)\s*\(.*\)\s*[^\s{].*;\s*$|^\s*(\}\s*)?else\s+[^\s{i]`

## Comments

- `comment-line-style` Use `//` comments, not `/* … */` comments, also for comments on more than one line. Exception: use `/* … */` to comment out a parameter in a parameter list. A JSDoc comment starts with `/**`. Level: recommended. Source: [MDN JS code examples, Use single-line comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#use_single-line_comments). Check: violation `^\s*/\*([^*!#@][^*]*)?$`
- `comment-space` Put a space after `//`. Level: recommended. Source: [MDN JS code examples, Use single-line comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#use_single-line_comments). Check: violation `(^|[ \t])//[^ /\t#!@=]`
- `comment-form` Start a comment with a capital letter, and do not end it with a period. Level: recommended. Source: [MDN JS code examples, Use single-line comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#use_single-line_comments). Check: review
- `comment-own-line` Put each comment on its own line, above the code that it tells about. Exception: put the expected output of a log call in a comment after the call. Level: recommended. Source: [MDN JS code examples, Use single-line comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#use_single-line_comments). Check: review
- `comment-intent` Write a comment to show the intent of the code. Do not repeat the code in words. Level: recommended. Source: [MDN JS code examples, Comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#comments). Check: review

## JSDoc

- `jsdoc-start` Start each JSDoc comment with `/**`. The JSDoc parser ignores a comment that starts with `/*` or with three or more stars. Level: required. Source: [JSDoc, Getting started](https://jsdoc.app/about-getting-started). Check: violation `^\s*/\*(\*\*+)?\s*@(param|returns?|type|typedef|callback|property)\b`
- `jsdoc-placement` Put a JSDoc comment immediately before the code that it documents. Level: recommended. Source: [JSDoc, Getting started](https://jsdoc.app/about-getting-started). Check: review

## Naming

- `name-function-camel` Use camel case for function names, with a lowercase first letter. Do not use Pascal case. Level: recommended. Source: [MDN JS code examples, Function names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#function_names). Check: violation `\bfunction\s*\*?\s+[A-Z]`
- `name-class-pascal` Use Pascal case for class names. Use camel case for the names of properties, methods, and object instances. Level: recommended. Source: [MDN JS code examples, Object names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#object_names). Check: violation `\bclass\s+[a-z][\w$]*\s*(\{|extends\s)`
- `name-variable-camel` Use camel case for variable names, and do not use underscores. Level: recommended. Source: [MDN JS code examples, Variable names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#variable_names). Check: violation `\b(let|const|var)\s+[a-z][a-z0-9]*_[A-Za-z0-9]`
- `name-semantic` Use short names with a clear meaning, and avoid uncommon abbreviations. Exception: a loop counter such as `i` or `j` can have a short name. Level: recommended. Source: [MDN JS code examples, Variable names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#variable_names). Check: review
- `name-no-hungarian` Do not use Hungarian notation, such as `bBought` or `sName`. Level: recommended. Source: [MDN JS code examples, Variable names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#variable_names). Check: review
- `name-collection-plural` Give a collection the plural name of its items, such as `cars`, not a type name such as `carArray`. Exception: you can use a type name when an example shows a feature without a practical context. Level: recommended. Source: [MDN JS code examples, Variable names](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#variable_names). Check: review

## Strings

- `template-literal-insert` Use a template literal to insert values into a string. Do not join strings with `+`. Level: recommended. Source: [MDN JS code examples, Template literals](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#template_literals). Check: violation `["'][ \t]*\+[ \t]*[A-Za-z_$(]|[A-Za-z0-9_$)\]][ \t]*\+[ \t]*["']`
- `template-literal-no-subst` If a string has no substitutions, use a normal string literal, not a template literal. Level: recommended. Source: [MDN JS code examples, Template literals](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#template_literals). Check: violation `^\s*[^\s*/][^\x60]*[=(,:\[][ \t]*\x60[^\x60$\\]*\x60`
