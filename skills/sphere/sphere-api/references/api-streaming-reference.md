# Reference: Server-Streaming (SSE) Responses

Local copy of https://go-sphere.github.io/docs/guides/api-definitions/ (synced 2026-09-07).
Covers server-streaming RPCs over SSE.
Unary binding rules live in `api-binding-basics-reference.md`.

Where a generic example here conflicts with a scaffold convention or a rule in this skill,
follow the skill.
## Server-Streaming Responses

Add `stream` to the reply type to expose a server-streaming RPC as SSE:

```protobuf
rpc Watch(WatchRequest) returns (stream WatchResponse) {
  option (google.api.http) = { get: "/v1/watch/{topic}" };
}
```

`protoc-gen-sphere` generates a push-style service method:

```go
Watch(context.Context, *WatchRequest, func(*WatchResponse) error) error
```

Request fields use the same URI, query, header, form, and JSON binding rules as
unary methods. Each `send` becomes one SSE JSON event. The default runtime ends
a successful stream with a `done` event and a committed failure with an `error`
event. See the official [Server Streaming](https://go-sphere.github.io/docs/guides/server-streaming/)
guide for implementation, wire format, resume, and operational guidance.

Only server-streaming is supported by the HTTP generator. Client-streaming and
bidirectional RPCs are skipped with a warning. Do not use `response_body` on a
stream: the generator warns and sends each whole reply message.

## Contract Checks

1. Give the client a rule for each way a stream ends: `done`, `error`, and a broken connection without either.
2. Use server streams only. Model uploads and two-way conversations as unary calls or another transport.
