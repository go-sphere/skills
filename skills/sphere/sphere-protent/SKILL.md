---
name: sphere-protent
description: Write protent tables (proto messages with sphere.protent options), their migrations, and services on the generated client. Use when adding or changing a table, index, foreign key, or query in a go-sphere project of the orm layout or any project with protoc-gen-protent — including protent 建表, 加字段, 加索引, 数据库迁移. Not for Ent schemas — that is `sphere-ent`.
---

# protent Tables and Services

Turn an approved data model into proto messages that are tables, and use the generated client in
services. The message is the only model: queries return what `protoc-gen-go` generates.

## Inputs

Do not start before these are known:

1. The project uses protent: `go.mod` requires `github.com/go-sphere/protent`. If it uses Ent, stop and use `sphere-ent`.
2. The entities and fields are settled. If they are not, stop and use `interview-me`.
3. The database: read the function that opens it. SQLite, MySQL and PostgreSQL treat some options differently. PostgreSQL needs a version after v0.1.0-rc.1.

## Steps

1. Find where the tables are. In the orm layout that is `proto/dbpb/dbpb.proto`. Elsewhere, search the protos for `sphere.protent.table`.
2. Read `buf.gen.yaml`: the `out` directory and the `func.<name>` parameters of `protoc-gen-protent`.
3. Write or change the messages. Choose each option from the table in the tables reference.
4. Generate. In the orm layout run `make gen/proto`. Elsewhere run `buf generate`. Fix every error it names.
5. Inspect the migration plan and statements with `PlanMigration` or `WriteMigration`, as the migration reference shows.
6. Write the service code on the generated client. Take the pattern from the services reference.
7. Test on a real database file or server, with a second connection where requests can overlap.
8. Run the project's gate, normally `make check`, and report.

## Reference Map

| Read | When |
|------|------|
| [references/tables.md](references/tables.md) | Always, before step 3 — field types, options, and how to choose them |
| [references/migration.md](references/migration.md) | Before step 5, or when a table that has rows changes |
| [references/services.md](references/services.md) | Before writing or reviewing any code that uses the generated client |

## Rules

1. Never edit the generated client. The next generation overwrites it.
2. Name the fields of an update that comes from a request with `protent.Only`. Without it, zero fields overwrite the stored values.
3. Compare field names from a request with a list of allowed ones before they reach `Only`, or a user can change any column.
4. Clear sensitive columns before a message leaves the service: `<table>.Redact(m)`, or `protent.RedactDeep(res)` for a response around it. Queries return them.
5. Never log a table message that has sensitive columns. Printing shows them.
6. Never build a SQL string or a `sqljson` path from input. Pass values as arguments, and use `protent.JSON*` for JSON column queries.
7. Put the condition of a concurrent change into `Where` of the update. Reading, comparing in Go, and writing loses updates.
8. Load relations with `Load…(ctx, ms, opts...)` or `GetMany(ctx, ids, opts...)` for all messages at once. Never query in a loop.
9. Inside `WithTx`, use only `tx`. The outer client writes outside of the transaction, and blocks on SQLite.
10. Do not reuse or renumber proto fields. Reserve the number of a removed field.
11. Import `github.com/go-sphere/protent/ent/dialect/sql`, never `entgo.io/ent`. The types differ.
12. Add an index only for a query that exists, and name that query in the report.

## Output

Report in this order:

1. The tables and columns that changed, and the option chosen for each index, foreign key, and check.
2. The `PlanMigration` risk summary and migration statements, and which of them rebuild a table or can fail on existing rows.
3. The service methods, and for each write that can overlap with itself: what keeps it correct.
4. The commands that ran and their results.
5. What the user must do on the server, such as a backup or cleaning rows before a new foreign key.

## Related Skills

- Upstream — `spec` supplies the entities; `interview-me` settles an open data model. When neither exists, work from the entities the user names.
- Downstream — `sphere-feature` for the HTTP contract, wiring, and delivery of the feature in a scaffold project. Hand off once the client compiles.
- Boundary — `sphere-ent` owns Ent schemas; this skill owns tables with `sphere.protent` options and code on their client.
- Companion — `sphere-api` when request and response messages are designed in the same change.
- If a referenced skill is not installed in this session, name it in the handoff message and continue with the current artifact; do not stall.
