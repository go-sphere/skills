# Source of Truth and Generated Files

`.sphere/layout.json` is authoritative for the project you are in. Use this file as the fallback and
the explanation. A file can be handwritten here and still be `mixed` in
[layout-contract-and-ownership.md](layout-contract-and-ownership.md): then edit it carefully.

## Edit These

| Layer | Path | Holds |
|-------|------|-------|
| API contract | `proto/**` except `proto/entpb/**` | Services, RPCs, messages, errors |
| DB schema | `internal/pkg/database/schema/**` | Ent schema definitions |
| Bind and map registration | `cmd/tools/gen/entcrud/main.go` | One `conf.NewEntity` entry per exposed entity, with `WithIgnoreFields` |
| Service | `internal/service/**` | Business API implementation |
| DAO | `internal/pkg/dao/**` | Query and mutation orchestration |
| Render | `internal/pkg/render/**` except `entbind` and `entmap` | Response conversion, masking |

## Never Edit These

| Generated | Path | Comes from |
|-----------|------|------------|
| API code | `api/**` | `proto/**` |
| Ent code | `internal/pkg/database/ent/**` | `internal/pkg/database/schema/**` |
| Bind and map | `internal/pkg/render/{entbind,entmap}/**` | `cmd/tools/gen/entcrud/main.go` |
| Ent messages | `proto/entpb/entpb.proto` | `internal/pkg/database/schema/**` |
| Swagger | `swagger/**` | `proto/**` |
| DI code | `cmd/app/wire_gen.go` | `wire.go` files |
| Example config | `config_gen.json` | `internal/config/**`, with `make gen/conf`. It writes `config.json` only when missing; edit that one for local settings |
| Build output | `build/**`, `var/**` | the build |
| Dependency locks | `buf.lock`, `go.sum` | `buf dep update`, `go mod tidy` |

## When Generated Code Does Not Fit

1. Find the source file that owns the change in the second table.
2. Edit that source only.
3. Run its generator.
4. Fix compile errors in service, DAO, and render code.
5. Run the tests again.
