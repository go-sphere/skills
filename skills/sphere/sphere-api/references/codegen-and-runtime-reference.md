# Reference: Codegen and Runtime Assumptions

What the generators produce from a contract, and how the runtime sends it. Background:
[protocol and codegen](https://go-sphere.github.io/docs/concepts/protocol-and-codegen/) and
[HTTP runtime](https://go-sphere.github.io/docs/guides/http-runtime/).

## Proto Packages

| Import | Use for |
|--------|---------|
| `google/api/annotations.proto` | HTTP method and path of an RPC |
| `sphere/binding/binding.proto` | Where a request field binds from; extra struct tags |
| `sphere/errors/errors.proto` | HTTP status, message, and optional reason of an error enum value |
| `sphere/options/options.proto` | Key/value metadata on RPCs for a non-HTTP transport, such as bot commands |
| `buf/validate/validate.proto` | Field constraints; the generated handler runs them after binding |

## File Layout

```text
proto/
├── shared/v1/    # messages used by several services
├── api/v1/       # public API: one service per file, with its own error enum
└── dash/v1/      # dashboard services
```

## What Each Generator Produces

| Generator | Output |
|-----------|--------|
| `protoc-gen-go` | Message and enum types |
| `protoc-gen-sphere-binding` | Struct tags on those types |
| `protoc-gen-sphere` | `XxxServiceHTTPServer` interface, handlers, and route registration |
| `protoc-gen-sphere-errors` | Go error methods on the error enum |
| `protoc-gen-route` | Non-HTTP routes; Telegram layout only |

Swagger is generated from the same contract, and a frontend makes its TypeScript client from Swagger. The official layouts ignore
`api/` and `swagger/` in git. Follow the project's `.gitignore`.

## What Clients Receive

| RPC | Success | Failure |
|-----|---------|---------|
| Unary | `{"success": true, "data": <reply>}` | `{"success": false, "code": <enum value>, "message": "..."}` with the HTTP status of the enum value |
| Server stream | One SSE JSON event per reply, then `done` | JSON error before the first event is sent, an SSE `error` event after it |

Do not put `success`, `code`, or `message` wrapper fields in a reply message. The runtime adds them.
