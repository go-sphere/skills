# Codegen Chain, HTTP Runtime, and Reuse

Which plugin produces what, which HTTP primitives generated code expects, and which packages to reuse.

## Code Generation Chain

The chain is layout-dependent. Read the project's `buf.gen.yaml` and `buf.binding.yaml` instead
of assuming a fixed chain.

| Plugin | Where it runs |
|--------|---------------|
| `protoc-gen-go` | all layouts |
| `protoc-gen-sphere-binding` | all layouts (via `buf.binding.yaml`) |
| `protoc-gen-sphere` | all layouts |
| `protoc-gen-sphere-errors` | all layouts |
| `protoc-gen-route` | only layouts with a non-HTTP transport (currently the Telegram layout) |

Do not expect `protoc-gen-route` output in a layout whose `buf.gen.yaml` does not declare it.

## HTTP Framework (httpx)

`server/httpz` is built on `httpx`, a unified HTTP framework abstraction:

- **`httpx/stdx`** (`net/http`) — the supported adapter, used by the official templates
- **`x/ginx`**, **`x/fiberx`**, **`x/echox`**, **`x/hertzx`** in `github.com/go-sphere/x` — not actively
  maintained; keep one a project already uses, but do not introduce one

Core interfaces: `Handler`, `Middleware`, `Router`, `Engine`, `Context`.

Generated handlers call `ctx.BindJSON`, `ctx.BindQuery`, `ctx.BindURI`, `ctx.BindHeader`, or
`ctx.BindForm`, and wrap results with `httpz.WithJson`. Never write or generate handlers that
take `*gin.Context`.

## Reuse-First Catalog

Before implementing new capability, check whether an existing Sphere package already covers it.
Do not duplicate behavior from this list. Document the reuse decision in the final report.

| Category | Available packages |
|----------|--------------------|
| Lifecycle/bootstrapping | `core/boot`, `core/task` |
| HTTP transport | `server/httpz`, `httpx` |
| Auth/authorization | `server/auth/*`, `server/middleware/auth` |
| Middleware | `server/middleware/*` (`cors`, `deadline`, `logger`, `online`, `ratelimiter`, `requestid`, `selector`, `stack`, `telemetry`) |
| Caching | `cache/*` (Redis, Memory, BadgerDB) |
| Storage | `storage/*` (`s3`, `qiniu`, `local`, `fileserver`, `kvcache`) |
| Logging | `log/*` |
| Message queue | `github.com/go-sphere/x/mq`, `x/mq/redis`, `x/mq/memory` (module `x/mq`) |
| Search | `github.com/go-sphere/x/search`, `x/search/meilisearch` (module `x/search`) |
| Scheduling | `github.com/go-sphere/x/scheduler`, `x/scheduler/cron`, `x/scheduler/asynq` (module `x/scheduler`) |
| Infrastructure | `infra/*` (Redis client, SQLite) |
| Utilities | `utils/*` |
| Core helpers | `core/pool`, `core/safe` |

Placement rule: a helper that is useful across unrelated projects and imports nothing from the
project module belongs in a versioned go-sphere library, not copied into the project. Conversely,
never push product-specific logic into layout-owned helpers.
