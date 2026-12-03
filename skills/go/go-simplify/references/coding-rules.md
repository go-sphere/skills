# Coding Rules

The audit measures code against these four rules. Each rule names the excess it flags and the
floor it protects. A match on the excess side is a candidate finding. Anything on the floor side
is never a finding, however redundant it looks.

## The Four Rules

| ID | Rule |
|----|------|
| R1 | **No over-defense.** Handle risk from the current requirements, the input contract, and the real call paths. Do not add fallbacks, retries, locks, or concurrency for imagined scenarios. An extra defense needs its trigger condition, risk evidence, and complexity cost stated, and the user's approval, before it is added. Necessary error handling, resource release, and concurrency safety are always kept. |
| R2 | **Validate at the boundary, trust the contract inside.** Validate external input once, where it enters trusted business logic. Inside, pass guarantees through explicit types and function contracts. Do not re-check, layer by layer, a condition that is already guaranteed and has not changed. Business constraints a type cannot express are still validated explicitly. Re-validate when state changes or data crosses a new trust boundary. |
| R3 | **No premature abstraction.** Implement simple, single-use logic where it is used. Extract a function or introduce an abstraction only when it clearly improves readability, removes real duplication, or isolates a real dependency. Do not add helpers, interfaces, generics, or layers for imagined reuse or extension. |
| R4 | **Explicit errors, simple flow.** Report ordinary failure through `error`. Check every error and return early to keep nesting shallow. Never swallow an error. Never use `panic`/`recover` in place of ordinary error handling. Never drop a necessary `if err != nil`. Keep logic that one function expresses clearly in one function; split by responsibility only when it is complex. |

## Rule to Finding Map

| Rule | Excess it flags | Pattern IDs | Floor it protects |
|------|-----------------|-------------|-------------------|
| R1 | Fallbacks, retries, locks, goroutines, or channels for a scenario no caller produces | V1, V3, F1–F3 | Error handling, resource release, concurrency safety (whitelist 10–11) |
| R2 | Re-checks of a guaranteed, unchanged condition | V2, V5, D9, F4 | Boundary validation, untyped business constraints, re-validation after a change or a trust crossing (whitelist 12) |
| R3 | Helpers, interfaces, generics, or layers with one user and no stated gain | D1–D7, A1–A4 | Abstractions with a stated gain; layers a layout contract mandates (whitelist 13) |
| R4 | Deep nesting, needless splits, swallowed errors, `panic`/`recover` as control flow | V4, V6, E1–E4 | Every necessary `if err != nil` |

Over-optimization (O1–O4) has no rule of its own. It is excess measured against the absence of a benchmark.

## Action by Finding

| Finding | Bucket |
|---------|--------|
| Unexported excess, proven dead or equivalent, not referenced by tests | Change now |
| Excess on the exported API | Report only |
| A fix that changes behavior: surfacing a swallowed error, replacing `panic`/`recover`, adding missing validation | Report only |
| A defense you believe is missing | Report only, with its trigger condition, risk evidence, and complexity cost (R1) |
| Removing a lock, retry, or goroutine without a full caller proof | Report only |
| Anything on a rule's floor | Keep |

## R1 Patterns: Speculative Defense

### F1. Retry around a deterministic call

```go
for i := 0; i < 3; i++ {
    if v, err = parseConfig(b); err == nil { break }   // local and pure: a retry cannot change the result
}
```

Change now only when the callee is local and deterministic (parsing, validation, pure computation).
A retry around I/O, a driver, or a remote call goes to report only, unless a comment names the
transient error it absorbs, which puts it on whitelist item 3.

### F2. Lock on state only one goroutine touches

A mutex guarding a field of an unexported type that is built, used, and dropped inside one function
or one goroutine. Proof required: name every goroutine that can reach the value, and show none is
spawned. An exported type, or a value stored where an exported API can reach it, goes to report only.
Run `go test -race` on the package after the change.

### F3. Fallback for a value the contract guarantees

```go
name := cfg.Name
if name == "" { name = "default" }   // but New() already rejects an empty Name
```

Delete only when the guarantee comes from one constructor or validator that every path passes through.
A fallback for external input stays: it is the boundary.

## R2 Patterns: Repeated Internal Validation

### F4. The same check at every layer

```go
func (s *Service) Get(id int64) error {
    if id <= 0 { return errBadID }
    return s.repo.get(id)
}
func (r *repo) get(id int64) error {
    if id <= 0 { return errBadID }   // id is unchanged since the boundary
    ...
}
```

Keep the check at the boundary (the handler or the exported entry point). Delete the inner copies only
when every caller is unexported and passes the value unchanged. When the inner layer is also reached
from another entry point, it is a boundary too: keep it.

## R3 Patterns: Premature Abstraction

### A1. Single-use helper with no readability gain

An unexported function with one call site whose body is shorter than its call plus signature, or reads
the same inline. Inline it. Keep it when it is used in a `defer` (pitfall T2), when tests reference it,
or when its name explains a non-obvious step better than a comment would.

### A2. Interface with one implementation

An unexported interface with one implementation, no test fake, and no `//go:generate` mock directive.
Replace it with the concrete type. Keep it when it isolates a real dependency: a database, an HTTP
client, a clock, the filesystem, or a third-party SDK (pitfall T10).

### A3. Generic function with one instantiation

An unexported generic function or type used with exactly one type argument. Make it concrete.

### A4. Pure forwarding layer

A function or type whose every method forwards to the next layer unchanged. Report only. Layers the
project's layout contract mandates are not excess (whitelist item 13).

## R4 Patterns: Error Handling and Flow

### E1. Nesting an early return flattens

```go
if err == nil {
    if v != nil { ...long body... }
}
return err
```

Invert into early returns. Behavior must stay identical (pitfall T9). Change now.

### E2. One function split into fragments

A function split into unexported steps, each called exactly once in sequence, that reads more clearly
as one function. Inline them. Keep the split when each step owns a separate responsibility and the
whole would be long.

### E3. Swallowed error

`_ = f()` on a call whose failure matters, `if err != nil { log.Print(err) }` with execution going on
as if it succeeded, or `return nil` after a failed call. Report only: surfacing the error changes behavior.
An intentional discard with a comment giving the reason is not a finding.

### E4. `panic`/`recover` as control flow

A `panic` used to unwind ordinary failure, paired with a `recover` that turns it back into an error.
Report only. Not a finding: `Must*` constructors, `init`-time programmer errors, and whitelist item 2.
