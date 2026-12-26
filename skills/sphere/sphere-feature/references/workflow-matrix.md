# Workflow Sequences and Commands

Paths below use the standard layout. The simple layout has no Ent or schema layer, and the orm
layout uses protent instead of Ent. Confirm the variant in
[layout-contract-and-ownership.md](layout-contract-and-ownership.md) before a Schema-first workflow.

## Sequences

Run the sequence for the workflow you classified in `SKILL.md`. Do not reorder the steps.

### Contract-first

1. Classify every target path against `.sphere/layout.json`.
2. Edit `proto/**`: service, rpc, message, HTTP annotation, validation, error changes.
3. Run `make gen/proto`.
4. Resolve the generated impact in `internal/service/**` (implement the generated server
   interface), `internal/pkg/dao/**` (query and mutation support), and non-generated files under
   `internal/pkg/render/**` (response shaping, error mapping).
5. Run `make gen/docs` when the HTTP contract or docs changed.
6. Run `make test`, then `make check` before delivery.
7. Verify every generated diff is consumed.

### Schema-first

1. Classify every target path against `.sphere/layout.json`. `schema/**` and `cmd/tools/**` are
   commonly `mixed` or `layout_owned`.
2. Edit `internal/pkg/database/schema/**`: fields, relations, indexes.
3. Verify bind/map registration in `cmd/tools/gen/entcrud/main.go` (`conf.NewFilesConf`).
4. Review `WithIgnoreFields` for sensitive and system fields.
5. Run `make gen/proto`.
6. Resolve the impact in `internal/service/**`, `internal/pkg/dao/**`, and
   `internal/pkg/render/**`. Extend `proto/**` only if the external contract needs new fields.
7. Run `make test`, then `make check` before delivery.
8. Verify query paths align with the index intent.

In the orm layout, replace steps 2 to 5: edit the table messages in `proto/dbpb/dbpb.proto`, run
`make gen/proto`, and read the statements of the migration. The `sphere-protent` skill has the details.
There is no `cmd/tools/gen/entcrud`, `dao`, or `render` to update.

### Service-only

1. Edit only non-generated code: `internal/service/**` (orchestration),
   `internal/pkg/dao/**` (query composition), non-generated `internal/pkg/render/**` (masking,
   shaping), and optionally `internal/biz/**` (shared domain orchestration).
2. Keep proto and schema stable.
3. Run `make test`, then `make check` before delivery.
4. Verify there is no API regression.

### Cross-layer

Run Contract-first, and do steps 2-4 of Schema-first before its step 3. When the primary change is
the schema, start with Schema-first and edit `proto/**` in its step 6.

## Commands

Use Make targets, not raw `go test ./...`, so the project's generation and lint steps run. Run
`make help` first: a layout exposes only the targets it supports.

| When | Command | Result |
|------|---------|--------|
| Proto or schema changed | `make gen/proto` | Ent, proto, bind, and map code. Runs `make gen/db` first |
| Only Ent code is needed | `make gen/db` | Ent code and `proto/entpb` |
| HTTP contract changed | `make gen/docs` | Swagger |
| HTTP contract changed and a frontend uses it | `make gen/docs`, then the frontend's own command | TypeScript client. In `sphere-admin`: `pnpm gen:api` with `SPHERE_SWAGGER`. |
| A constructor or provider changed | `make gen/wire` | `cmd/app/wire_gen.go`, written by Silk |
| Proto or schema and a provider changed | `make gen/all` | Everything the layout generates, from a clean state |
| `api/**` changed and the Makefile has the target | `make codegen-baseline` | `codegen.sha256`; commit it |
| Behavior check | `make test` | Go tests |
| Before delivery, always | `make check` | Dependencies, format, lint, and tests |
| The project ships a binary | `make build` | Local binary |
