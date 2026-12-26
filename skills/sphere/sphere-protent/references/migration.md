# Migration

`client.Migrate(ctx)` compares the tables with the database and changes it. It adds and changes
columns and indexes. It drops no column and no table unless an option asks for it.

## Read the Statements First

`WriteMigration` writes the statements and runs none. Point it at a copy of the real schema, not at
an empty database:

```go
if err := client.WriteMigration(ctx, os.Stdout); err != nil {
	return err
}
```

Check the output for the cases in this table.

| Change | What happens | What to do |
|--------|--------------|------------|
| New `optional` column | NULL in the old rows | Nothing |
| New plain column | Zero, or `default`, in the old rows | Decide whether zero is right for them |
| New `required` column | The old rows get zero. `required` is checked on writes only | Fill them after the migration |
| Renamed field | A new empty column next to the old one | Set `name` to the old name, or copy the values |
| New unique index | Fails if two rows have the same value | Find and merge them first |
| New check | Fails if a row does not meet it | Correct those rows first |
| New `on_delete` | Fails if a row points to nothing, also where 0 stood for none | Delete those rows or set the column to NULL first |
| A smaller `size` | MySQL refuses values that do not fit | Shorten them first |
| `optional` removed | NULL becomes zero | Confirm that nothing tells the two apart |
| An enum gets `enum_string` | After v0.1.0-rc.1, fails if the column has numbers. Before, it succeeded and no row could be read | Convert the column and its values first: the README of `protent` has the statements |
| Any changed column on SQLite | The table is written again. Up to v0.1.0-rc.1, that dropped the columns of removed fields, and the triggers of the table | Back up the file first |
| Removed field or message | The column or table stays | Drop it by hand in a later release. On MySQL with v0.1.0-rc.1, drop a `repeated`, `map`, `text` or `bytes` column at once: it has no default, and every insert fails |

## Order of a Release

1. Back up the database.
2. Clean the rows that a new index, check, or foreign key would refuse.
3. Run the migration once, before the new version serves requests.
4. Start the new version.

A column that the old version still writes must stay until that version is gone. Split such a change
into two releases: add and fill the new column, then stop using the old one.

## Where It Runs

| Project | Place |
|---------|-------|
| orm layout | `internal/biz/task/dbinit.go` runs it at the start. Fine for one instance |
| Several instances | After v0.1.0-rc.1, the start works as well: one waits for the other. A command of its own before the rollout is still better for a long migration |

`Migrate` cannot run in a transaction. On SQLite the connection needs
`_pragma=foreign_keys(1)`. On MySQL and MariaDB every statement commits at once, so a migration
that fails halfway has done the first part: correct the cause and run it again. On PostgreSQL, rows
imported with their IDs do not move the sequence of the column. Set it afterwards:
`SELECT setval(pg_get_serial_sequence('orders', 'id'), (SELECT MAX(id) FROM orders))`.

## A Database Made by Ent

`Migrate` takes it over and keeps the rows. NULL becomes zero where the field is not `optional`.
Foreign keys of ent are dropped unless the column has `on_delete`. Set `name` on the table and columns
where the names differ, and compare the statements before the first run.
