# SQL tools

## Build

- `sqlite3-cli` sqlite3 command-line shell. Status: official. Use: runs SQL from a file (`.read FILE`, or input from a file), shows the schema (`.schema`), writes the database as SQL text (`.dump`). The option `-bail` stops at the first error. Command: `sqlite3 -bail <database> < <file>.sql`. Config: none. Checks: statement-semicolon. Source: [Command Line Shell For SQLite](https://www.sqlite.org/cli.html)

## Lint

- `sqlite3-lint` The `.lint` dot-command of the sqlite3 shell. Status: official. Use: reports possible problems in the schema. The CLI page does not list the options. Command: `sqlite3 <database> ".lint OPTIONS"`. Config: none. Checks: none. Source: [Command Line Shell For SQLite, Special commands](https://www.sqlite.org/cli.html#special_commands_dot_commands_)
- `sqlfluff` SQLFluff with the `sqlite` dialect. Status: community. Use: lints and formats SQL files. Command: `sqlfluff lint --dialect sqlite <files>`. Config: `.sqlfluff`. Checks: none. Source: [SQLFluff dialects](https://docs.sqlfluff.com/en/stable/reference/dialects.html)

## Format

- `sql-formatter` sql-formatter with the `sqlite` language. Status: community. Use: formats SQL files. Command: `sql-formatter --language sqlite <file>`. Config: `.sql-formatter.json`. Checks: none. Source: [sql-formatter](https://github.com/sql-formatter-org/sql-formatter)

## Test

- `integrity-check` `PRAGMA integrity_check`. Status: official. Use: checks the format and the consistency of a database file, and the UNIQUE, CHECK, and NOT NULL constraints. It gives one row `ok` when it finds no error. It does not find foreign key errors. Command: `sqlite3 <database> "PRAGMA integrity_check;"`. Config: none. Checks: none. Source: [Pragma statements, integrity_check](https://www.sqlite.org/pragma.html#pragma_integrity_check)
- `foreign-key-check` `PRAGMA foreign_key_check`. Status: official. Use: gives one row for each foreign key violation in the database, or in one table. Command: `sqlite3 <database> "PRAGMA foreign_key_check;"`. Config: none. Checks: rebuild-fk-check. Source: [Pragma statements, foreign_key_check](https://www.sqlite.org/pragma.html#pragma_foreign_key_check)
