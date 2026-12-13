# SQL style

SQLite has no official style guide for names, case, or layout. These rules come from the language reference.

## Literals and quotes

- `string-single-quotes` Put each string literal in single quotes. Write a single quote in a string as two single quotes, for example `'it''s'`. Level: required. Source: [SQL Language Expressions, Literal Values](https://www.sqlite.org/lang_expr.html#literal_values_constants_). Check: review
- `no-backslash-escapes` Do not use C-style escapes with a backslash in strings, because SQLite does not support them. Level: required. Source: [SQL Language Expressions, Literal Values](https://www.sqlite.org/lang_expr.html#literal_values_constants_). Check: violation `[A-Za-z]\\'[A-Za-z]`
- `no-double-quoted-strings` Do not put a string literal in double quotes. SQLite reads a double-quoted word that is not a known identifier as a string, so a misspelled identifier gives no error. Level: required. Source: [Quirks, Double-quoted String Literals](https://www.sqlite.org/quirks.html#double_quoted_string_literals_are_accepted). Check: violation `(?i)(\bvalues\s*\(\s*|\blike\s+|[=,]\s*)"[^"]*[^\w"][^"]*"`
- `no-single-quoted-identifiers` Do not put an identifier in single quotes. The keyword page cautions programmers not to use this fallback, and a future version can give an error. Level: required. Source: [SQLite Keywords](https://www.sqlite.org/lang_keywords.html). Check: violation `(?i)\b(table|into|from|join|index|update|references|on)\s+'\w+'\s*[(\s;,]`
- `identifier-double-quotes` To quote an identifier, use double quotes. Square brackets and grave accents are not standard SQL, and SQLite accepts them only for compatibility with other databases. Level: recommended. Source: [SQLite Keywords](https://www.sqlite.org/lang_keywords.html). Check: violation `\x60[A-Za-z_]\w*\x60|[\s(,.]\[[A-Za-z_]\w*\]`
- `quote-word-identifiers` Quote each identifier that is an English word, also when the parser does not need it. New versions of SQLite can add keywords. Level: recommended. Source: [SQLite Keywords](https://www.sqlite.org/lang_keywords.html). Check: review

## Comments and statements

- `comment-forms` Write a comment as `--` to the end of the line, or as `/* ... */`. Comments do not nest. Level: required. Source: [Comments](https://www.sqlite.org/lang_comment.html). Check: violation `/\*([^*]|\*[^/])*/\*`
- `statement-semicolon` End each SQL statement with a semicolon. Exception: the semicolons in the body of a CREATE TRIGGER statement do not end the statement. Level: required. Source: [Command Line Shell For SQLite, Marking The End Of An SQL Statement](https://www.sqlite.org/cli.html#marking_the_end_of_an_sql_statement). Check: review
