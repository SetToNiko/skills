# Kotlin practices

## Immutability

- `val-default` Always declare local variables and properties as `val`, not `var`, if they do not change after initialization. Level: required. Source: [Coding conventions, Immutability](https://kotlinlang.org/docs/coding-conventions.html#immutability). Check: review
- `immutable-collection-types` Always declare the collections that do not change with the read-only interfaces `Collection`, `List`, `Set`, or `Map`. Level: required. Source: [Coding conventions, Immutability](https://kotlinlang.org/docs/coding-conventions.html#immutability). Check: review
- `immutable-factories` Always use factory functions that return read-only collection types when possible, such as `listOf()` instead of `arrayListOf()`. Level: required. Source: [Coding conventions, Immutability](https://kotlinlang.org/docs/coding-conventions.html#immutability). Check: violation `\barrayListOf\(`

## Functions

- `expression-body` Prefer an expression body for a function whose body is a single expression. Level: recommended. Source: [Coding conventions, Functions](https://kotlinlang.org/docs/coding-conventions.html#functions). Check: review
- `default-params` Prefer functions with default parameter values to overloaded functions. Level: recommended. Source: [Coding conventions, Default parameter values](https://kotlinlang.org/docs/coding-conventions.html#default-parameter-values). Check: review
- `property-over-function` Prefer a property to a function when the code does not throw, is cheap or cached, and gives one result for one object state. Level: recommended. Source: [Coding conventions, Functions vs properties](https://kotlinlang.org/docs/coding-conventions.html#functions-vs-properties). Check: review
- `extension-functions` Consider an extension function, with the object as the receiver, for a function that works mainly on one object. Level: recommended. Source: [Coding conventions, Extension functions](https://kotlinlang.org/docs/coding-conventions.html#extension-functions). Check: review
- `extension-visibility` Restrict the visibility of extension functions as much as makes sense. Level: recommended. Source: [Coding conventions, Extension functions](https://kotlinlang.org/docs/coding-conventions.html#extension-functions). Check: review
- `infix-use` Declare a function `infix` only when it works on two objects with a similar role. Do not declare it `infix` if it changes the receiver. Level: required. Source: [Coding conventions, Infix functions](https://kotlinlang.org/docs/coding-conventions.html#infix-functions). Check: review
- `factory-name` Avoid the name of the class for a factory function, unless the function has no special semantics. Level: recommended. Source: [Coding conventions, Factory functions](https://kotlinlang.org/docs/coding-conventions.html#factory-functions). Check: review
- `platform-types` A public function that returns a platform type, and each property with a platform type initializer, must declare its Kotlin type explicitly. Level: required. Source: [Coding conventions, Platform types](https://kotlinlang.org/docs/coding-conventions.html#platform-types). Check: review

## Libraries

- `library-explicit-visibility` In libraries, always give the visibility of each member explicitly. Level: required. Source: [Coding conventions, Coding conventions for libraries](https://kotlinlang.org/docs/coding-conventions.html#coding-conventions-for-libraries). Check: review
- `library-explicit-types` In libraries, always give the return types of functions and the types of properties explicitly. Level: required. Source: [Coding conventions, Coding conventions for libraries](https://kotlinlang.org/docs/coding-conventions.html#coding-conventions-for-libraries). Check: review

## Control flow

- `expression-forms` Prefer the expression form of `try`, `if`, and `when`. Level: recommended. Source: [Coding conventions, Conditional statements](https://kotlinlang.org/docs/coding-conventions.html#conditional-statements). Check: review
- `nullable-boolean` When a condition uses a nullable `Boolean`, compare it with `== true` or `== false`. Level: required. Source: [Coding conventions, Nullable Boolean values in conditions](https://kotlinlang.org/docs/coding-conventions.html#nullable-boolean-values-in-conditions). Check: review
- `higher-order-loops` Prefer higher-order functions such as `filter` and `map` to loops. Level: recommended. Source: [Coding conventions, Loops](https://kotlinlang.org/docs/coding-conventions.html#loops). Check: review
- `foreach` Prefer a regular `for` loop to `forEach`, unless the receiver is nullable or `forEach` is part of a longer call chain. Level: recommended. Source: [Coding conventions, Loops](https://kotlinlang.org/docs/coding-conventions.html#loops). Check: review
- `exclusive-range` Use the `..<` operator for a loop over a range with an exclusive upper bound. Level: required. Source: [Coding conventions, Loops on ranges](https://kotlinlang.org/docs/coding-conventions.html#loops-on-ranges). Check: violation `\.\.\s*\w+\s*-\s*1\b`
- `when-guard-parens` Use parentheses when a guard condition of `when` combines several boolean expressions. Level: required. Source: [Coding conventions, Guard conditions in when expression](https://kotlinlang.org/docs/coding-conventions.html#guard-conditions-in-when-expression). Check: violation `\bis [A-Za-z_][\w.]* if [^(].*(\|\||&&)`

## Lambdas

- `it-convention` In short lambdas that are not nested, use the `it` convention, and do not declare the parameter. Level: recommended. Source: [Coding conventions, Lambda parameters](https://kotlinlang.org/docs/coding-conventions.html#lambda-parameters). Check: review
- `nested-lambda-params` In nested lambdas with parameters, always declare the parameters explicitly. Level: required. Source: [Coding conventions, Lambda parameters](https://kotlinlang.org/docs/coding-conventions.html#lambda-parameters). Check: review
- `lambda-single-exit` Avoid several labeled returns in a lambda. Give the lambda a single exit point where possible. Level: recommended. Source: [Coding conventions, Returns in a lambda](https://kotlinlang.org/docs/coding-conventions.html#returns-in-a-lambda). Check: review
- `lambda-no-last-label` Do not use a labeled return for the last statement in a lambda. Level: required. Source: [Coding conventions, Returns in a lambda](https://kotlinlang.org/docs/coding-conventions.html#returns-in-a-lambda). Check: review

## Strings

- `string-templates` Prefer string templates to string concatenation. Level: recommended. Source: [Coding conventions, Strings](https://kotlinlang.org/docs/coding-conventions.html#strings). Check: violation `"[ \t]*\+[ \t]*[A-Za-z_(]|[A-Za-z_)][ \t]*\+[ \t]*"`
- `multiline-strings` Prefer multiline strings to `\n` escape sequences in regular string literals. Level: recommended. Source: [Coding conventions, Strings](https://kotlinlang.org/docs/coding-conventions.html#strings). Check: violation `"[^"]*\\n`
- `trimindent` To keep the indentation in multiline strings, use `trimIndent` when the string needs no internal indentation, or `trimMargin` when it does. Level: required. Source: [Coding conventions, Strings](https://kotlinlang.org/docs/coding-conventions.html#strings). Check: review
- `template-braces` Do not use curly braces for a simple variable in a string template. Use them only for longer expressions. Level: required. Source: [Coding conventions, String templates](https://kotlinlang.org/docs/coding-conventions.html#string-templates). Check: violation `\$\{[A-Za-z_]\w*\}`

## Idioms

- `data-class` Model DTO-style classes as `data class`, which gives `equals()`, `hashCode()`, `toString()`, `copy()`, and `componentN()` functions. Level: recommended. Source: [Idioms, Create DTOs (POJOs/POCOs)](https://kotlinlang.org/docs/idioms.html#create-dtos-pojos-pocos). Check: review
- `inline-value-class` Use inline value classes for type-safe values, so that a mix-up of two ids, such as `EmployeeId` and `CustomerId`, gives a compilation error. Level: recommended. Source: [Idioms, Use inline value classes for type-safe values](https://kotlinlang.org/docs/idioms.html#use-inline-value-classes-for-type-safe-values). Check: review
- `named-arguments` Use named arguments for several parameters of one primitive type, or for `Boolean` parameters, unless the context makes their meaning clear. Level: required. Source: [Coding conventions, Named arguments](https://kotlinlang.org/docs/coding-conventions.html#named-arguments). Check: review
- `apply-config` Use `apply` to configure the properties that the constructor of the object does not take. Level: recommended. Source: [Idioms, Configure properties of an object (apply)](https://kotlinlang.org/docs/idioms.html#configure-properties-of-an-object-apply). Check: review
