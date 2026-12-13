# SQL organization

SQLite has no official rules for file names or the layout of SQL files. These rules come from the language reference.

## Schema files

- `if-not-exists-no-change` `CREATE TABLE IF NOT EXISTS` has no effect when a table or a view with the same name exists. It does not change the existing table. Exception: an existing index with the same name still gives an error. Level: recommended. Source: [CREATE TABLE, The CREATE TABLE command](https://www.sqlite.org/lang_createtable.html#the_create_table_command). Check: review
- `fk-parent-not-checked` CREATE TABLE does not check the parent table or the parent key of a foreign key. Make sure that the parent table and its key exist. Level: recommended. Source: [Foreign Key Support, CREATE, ALTER and DROP TABLE commands](https://www.sqlite.org/foreignkeys.html#fk_schemacommands). Check: review
- `parent-key-in-table` Declare each parent key with a PRIMARY KEY or UNIQUE constraint in the definition of the parent table, not with a separate UNIQUE index. A dropped UNIQUE index can leave child rows without a parent row and give no error. Level: recommended. Source: [Foreign Key Support, CREATE, ALTER and DROP TABLE commands](https://www.sqlite.org/foreignkeys.html#fk_schemacommands). Check: review
- `user-version` To keep an integer of the application in the database file, use `PRAGMA user_version`. SQLite does not use this value. Level: recommended. Source: [Pragma statements, user_version](https://www.sqlite.org/pragma.html#pragma_user_version). Check: review

## Triggers and CTEs

- `temp-trigger-scope` A TEMP trigger on a table that is not TEMP runs only for the changes of the application that made it. Other applications do not run the trigger. Level: recommended. Source: [CREATE TRIGGER, TEMP Triggers on Non-TEMP Tables](https://www.sqlite.org/lang_createtrigger.html#temp_triggers_on_non_temp_tables). Check: review
- `with-position` Put a WITH clause only at the start of a top-level SELECT or of a subquery. Do not use a WITH clause in CREATE TRIGGER or before the second SELECT of a compound SELECT. Level: required. Source: [The WITH Clause, Limitations And Caveats](https://www.sqlite.org/lang_with.html#limitations_and_caveats). Check: review
