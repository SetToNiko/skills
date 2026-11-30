# Kotlin organization

## Packages and directories

- `package-lowercase` Names of packages are always lowercase and do not use underscores. Level: required. Source: [Coding conventions, Naming rules](https://kotlinlang.org/docs/coding-conventions.html#naming-rules). Check: violation `^\s*package\s+\S*[A-Z_]`
- `directory-follows-package` In pure Kotlin projects, the directory structure follows the package structure, with the common root package omitted. Level: recommended. Source: [Coding conventions, Directory structure](https://kotlinlang.org/docs/coding-conventions.html#directory-structure). Check: review
- `jvm-source-root` On JVM, Kotlin files are in the same source root as Java files, and each file is in the directory that matches its package statement. Level: recommended. Source: [Coding conventions, Directory structure](https://kotlinlang.org/docs/coding-conventions.html#directory-structure). Check: review

## Source file names

- `file-name-single-class` If a file contains a single class or interface (with related top-level declarations), name the file after it, with the `.kt` extension. Level: recommended. Source: [Coding conventions, Source file names](https://kotlinlang.org/docs/coding-conventions.html#source-file-names). Check: review
- `file-name-upper-camel` Use upper camel case for file names, such as `ProcessDeclarations.kt`. Level: required. Source: [Coding conventions, Source file names](https://kotlinlang.org/docs/coding-conventions.html#source-file-names). Check: review
- `file-name-no-util` Avoid meaningless words such as `Util` in file names. Level: recommended. Source: [Coding conventions, Source file names](https://kotlinlang.org/docs/coding-conventions.html#source-file-names). Check: review
- `file-name-multiplatform` In multiplatform projects, platform source set files with top-level declarations have a source set suffix, such as `Platform.jvm.kt`. Common source set files do not have one. Level: recommended. Source: [Coding conventions, Multiplatform projects](https://kotlinlang.org/docs/coding-conventions.html#multiplatform-projects). Check: review

## Source file organization

- `multiple-declarations` Place several declarations in one file when they are closely related and the file stays at a few hundred lines or fewer. Level: recommended. Source: [Coding conventions, Source file organization](https://kotlinlang.org/docs/coding-conventions.html#source-file-organization). Check: review
- `extensions-with-class` Put the extension functions that are relevant to all clients of a class in the same file as the class. Level: recommended. Source: [Coding conventions, Source file organization](https://kotlinlang.org/docs/coding-conventions.html#source-file-organization). Check: review
- `extensions-client-specific` Put the extension functions that make sense for one client only next to the code of that client. Level: recommended. Source: [Coding conventions, Source file organization](https://kotlinlang.org/docs/coding-conventions.html#source-file-organization). Check: review
- `no-extension-only-files` Avoid files that only hold all the extensions of one class. Level: recommended. Source: [Coding conventions, Source file organization](https://kotlinlang.org/docs/coding-conventions.html#source-file-organization). Check: review
- `file-annotations` Place file annotations after the file comment and before the `package` statement, with a blank line before the `package` statement. Level: required. Source: [Coding conventions, File annotations](https://kotlinlang.org/docs/coding-conventions.html#file-annotations). Check: review

## Class layout

- `class-member-order` Put the contents of a class in this order: property declarations and initializer blocks, secondary constructors, method declarations, then the companion object. Level: recommended. Source: [Coding conventions, Class layout](https://kotlinlang.org/docs/coding-conventions.html#class-layout). Check: review
- `no-sort-members` Do not sort method declarations alphabetically or by visibility, and do not separate regular methods from extension methods. Level: required. Source: [Coding conventions, Class layout](https://kotlinlang.org/docs/coding-conventions.html#class-layout). Check: review
- `nested-class-placement` Put nested classes next to the code that uses them. Put them after the companion object if they are for external use and the class does not refer to them. Level: required. Source: [Coding conventions, Class layout](https://kotlinlang.org/docs/coding-conventions.html#class-layout). Check: review
- `interface-implementation-order` When you implement an interface, keep the implementing members in the same order as the interface members. Level: required. Source: [Coding conventions, Interface implementation layout](https://kotlinlang.org/docs/coding-conventions.html#interface-implementation-layout). Check: review
- `overloads-adjacent` Always put overloads next to each other in a class. Level: required. Source: [Coding conventions, Overload layout](https://kotlinlang.org/docs/coding-conventions.html#overload-layout). Check: review
