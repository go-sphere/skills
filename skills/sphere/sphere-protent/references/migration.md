# Migration

`client.Migrate(ctx, opts...)` compares the tables with the database and changes it. It adds and
changes columns and indexes. It drops no column and no index unless an option asks for it, and
never drops tables. Options come from `protent` (`protent.MigrateOption`):

- `protent.DropColumns()` — drop columns whose fields were removed
- `protent.DropIndexes()` — drop indexes removed from table options
- `protent.WithoutForeignKeys()` — skip foreign-key constraint generation
- `protent.SchemaName(name)` — target a specific schema name

## Plan and Read Statements First

`PlanMigration` inspects schema drift and operational risk without changing the database, and
`WriteMigration` prints the statements (including multi-pass backfills) without running them. Point
them at a copy of the real schema, not at an empty database:

```go
plan, err := client.PlanMigration(ctx)
if err != nil {
	return err
}
if plan.HasDrift {
	log.Printf("max risk: %s, warnings: %v", plan.MaxRisk, plan.Warnings)
}
if err := client.WriteMigration(ctx, os.Stdout); err != nil {
	return err
}
```

`ChangeRisk` levels on `MigrationPlan.MaxRisk` and `Changes[i].Risk` are `RiskSafe`,
`RiskDataCheck`, `RiskTableRebuild`, and `RiskDestructive`. Check the plan and SQL for these cases:

| Change | What happens | What to do |
|--------|--------------|------------|
| New `optional` column | NULL in the old rows | Nothing |
| New plain scalar column | Zero, or `default`, in the old rows | Decide whether zero is right for them |
| New scalar `required` column | `NOT NULL DEFAULT <zero>` (or `default`); old rows get the default | Decide whether zero is right, or backfill before relying on it |
| New `required` on `optional`, `Timestamp`, or message | `NOT NULL` without a DB default unless `default` is set; `Migrate` fails if the table has rows | Add it nullable first, backfill existing rows, then add `required` |
| Renamed field | A new empty column next to the old one | Set `name` to the old name, or copy the values |
| New unique index | Fails if two rows have the same value (`RiskDataCheck`) | Find and merge them first |
| New check | Fails if a row does not meet it (`RiskDataCheck`) | Correct those rows first |
| New `on_delete` | Fails if a row points to nothing (`RiskDataCheck`), also where 0 stood for none | Delete those rows or set the column to NULL first |
| A smaller `size` | MySQL refuses values that do not fit | Shorten them first |
| `optional` removed | NULL becomes zero | Confirm that nothing tells the two apart |
| An enum gets `enum_string` | Fails if the column still has numbers | Convert the column and its values first: the README of `protent` has the statements |
| Any changed column on SQLite | The table is rebuilt (`RiskTableRebuild`), dropping triggers and removed columns | Back up the file first and ensure `PRAGMA foreign_keys=1` |
| Removed field or message | The column or table stays unless `protent.DropColumns()` is passed (`RiskDestructive`) | Drop it in a later release after the old code stops writing it |

## Order of a Release

1. Back up the database.
2. Clean the rows that a new index, check, or foreign key would refuse.
3. Run the migration once, before the new version serves requests.
4. Start the new version.

A column that the old version still writes must stay until that version is gone. Split such a change
into two releases: add and fill the new column, then stop using the old one.

## Versioned SQL and Atlas Workflows

For offline DDL export or versioned migration directories (`golang-migrate`, `goose`, Atlas), use
`github.com/go-sphere/protent/atlas` so Atlas dependencies stay out of application packages:

- `atlas.StateReader(dialectName, migrate.Tables, opts...)` — offline `migrate.StateReader` without a DB connection
- `atlas.WriteSQL(ctx, dialectName, os.Stdout, migrate.Tables, opts...)` — prints full desired DDL offline for Atlas `external_schema`
- `atlas.WriteVersionedDiff(ctx, drv, dir, name, migrate.Tables, opts...)` — writes a named diff file into a `migrate.Dir`

`PlanMigration` and `WriteMigration` remain authoritative when a migration requires multi-step
`NOT NULL` data backfills.

## Where It Runs

| Project | Place |
|---------|-------|
| orm layout | `internal/biz/task/dbinit.go` runs it at the start. Fine for one instance |
| Several instances | Start works as well (one waits for the other), though a separate migrate step is better for long migrations |

`Migrate` cannot run in a transaction. On SQLite the connection needs
`_pragma=foreign_keys(1)`. On MySQL and MariaDB every statement commits at once, so a migration
that fails halfway has done the first part: correct the cause and run it again. On PostgreSQL, rows
imported with their IDs do not move the sequence of the column. Set it afterwards:
`SELECT setval(pg_get_serial_sequence('orders', 'id'), (SELECT MAX(id) FROM orders))`.

## A Database Made by Ent

`ent2protent` (`github.com/go-sphere/protent/cmd/ent2protent`) converts Ent schemas into `.proto`
tables, deduplicating enums that share the same value set and printing a `buf.gen.yaml` snippet to
`stderr`. Before migrating production, run a read-only compatibility check against a **copy** of the
Ent database using `-check-dsn` (plus `-check-dialect` when `-dialect` has multiple dialects, and
`-proto-root` for external proto imports).

`Migrate` takes the database over and keeps the rows. NULL becomes zero where the field is not
`optional`. Ent foreign keys are dropped unless the column has `on_delete` (or pass
`protent.WithoutForeignKeys()`). Set `name` where table or column names differ, and inspect the
`PlanMigration` / `WriteMigration` output before the first run.
