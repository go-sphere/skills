# Reference: Router Path Conflict Rules (Gin / Fiber / Echo)

## Purpose

Prevent generated HTTP paths from causing runtime router conflicts or ambiguous matches across Go router backends used by Sphere (`stdx`/net/http, the official-template default, plus `gin`, `fiber`, `echo`, `hertz`). Generated handlers register on `httpx.Router`; the adapter still inherits the backend's radix/order rules.

## When To Load

Load this reference whenever the output includes service routes, path templates, wildcard segments, or backend portability claims.

## Source

- Gin source (router conflict/panic rules): https://raw.githubusercontent.com/gin-gonic/gin/master/tree.go
- HttpRouter README (Gin radix behavior model): https://raw.githubusercontent.com/julienschmidt/httprouter/master/README.md
- Fiber routing guide: https://raw.githubusercontent.com/gofiber/fiber/v2/docs/guide/routing.md
- Echo routing guide: https://raw.githubusercontent.com/labstack/echo/master/website/docs/guide/routing.md
- Hertz routing (CloudWeGo): https://www.cloudwego.io/docs/hertz/tutorials/basic-feature/route/
- Last synced by this skill update: 2026-08-23

## Why This Matters

A proto path that is syntactically valid can still fail at runtime, for example in Gin with panic patterns such as:

- `':task_id' in new path '/v1/tasks/:task_id/risks' conflicts with existing wildcard ':id' ...`

This skill must pre-check route compatibility before finalizing paths.

## Table of Contents

- [Gin / HttpRouter Rules (Strict)](#gin--httprouter-rules-strict)
- [Fiber Rules](#fiber-rules)
- [Echo Rules (Priority-driven)](#echo-rules-priority-driven)
- [Hertz](#hertz)
- [Cross-Backend Design Rules (Required)](#cross-backend-design-rules-required)
- [Pre-Delivery Route Conflict Check](#pre-delivery-route-conflict-check)
- [Required Fail-Fast Rule](#required-fail-fast-rule)

## Gin / HttpRouter Rules (Strict)

### Conflict-prone rules

1. Do not mix static and param routes for the same segment under the same method scope.
   - Example conflict pattern: `/user/new` vs `/user/:user`.
2. Keep wildcard name consistent at the same path depth/branch.
   - Example risky pair: `/v1/tasks/:id` and `/v1/tasks/:task_id/risks`.
3. Allow only one wildcard token per segment.
4. Wildcards must be named (no empty `:` or `*`).
5. Catch-all (`*name`) must appear only at the end of the path.

### Safe patterns

1. Prefer a canonical param name per resource branch (`:task_id` everywhere on `/tasks/...`).
2. Avoid sibling static-vs-param segment collisions for the same method.
3. Avoid catch-all routes in API contracts unless explicitly required.

## Fiber Rules

1. Raw Fiber evaluates routes in registration order, **but** Sphere's `fiberx` adapter sorts `httpx` routes by segment specificity (`Static > Param > Wildcard`) regardless of registration order.
2. Register any direct/native Fiber entries (`UseNative`, mounts, native routes) before `httpx` routes when they share paths, so `fiberx` reordering does not panic across middleware or mount boundaries.
3. Avoid ambiguous greedy wildcards (`*`, `+`) that can match more than intended.
4. Escape special parameter characters when needed as literals (for example custom method suffixes).

## Echo Rules (Priority-driven)

1. Match priority is `Static` > `Param` > `Match-any`.
2. Match-any (`*`) has one effective wildcard behavior in a route.
   - Multiple `*` tokens behave as first-wildcard-to-end semantics.
3. Although routes can be declared in any order, ambiguous wildcard design should still be avoided.

## Hertz

Hertz uses a radix tree similar to Gin. Treat it as Gin-strict for skill output:

1. Do not mix static and param routes at the same segment under the same method.
2. Keep wildcard names stable on a given branch.
3. Catch-all must be terminal.

## Cross-Backend Design Rules (Required)

Apply these rules to every generated route set:

1. Use one stable service-level prefix namespace (for example all `AdminService` routes under `/api/admin...`).
2. Use one canonical wildcard name per resource level.
3. Prefer explicit static action suffixes after stable resource params, for example:
   - `/v1/tasks/:task_id/risks`
   - `/v1/tasks/:task_id:cancel` (when framework escaping/runtime support is confirmed)
4. Avoid broad wildcard forms in business APIs:
   - avoid `/v1/tasks/*path` unless absolutely necessary.
5. Keep path segments unambiguous and deterministic.
6. Use each parameter name once per route, a group prefix included: `/v1/orgs/:id/users/:id` panics at registration on every `httpx` adapter. Write `/v1/orgs/:org_id/users/:id`.
7. If target backend is unknown, design for the strictest common subset (Gin-safe first).

## Pre-Delivery Route Conflict Check

Before final output, run a conceptual check list:

1. Build method-scoped route groups.
2. Verify each service has a unique/stable route namespace prefix.
3. For each depth level, detect static-vs-param sibling collisions.
4. Detect wildcard-name divergence at same branch depth.
5. Detect a parameter name used twice in one route.
6. Detect non-terminal catch-all usage.
7. Detect greedy wildcard overlaps that could shadow specific routes.
8. Confirm compatibility decision notes in output.

## Required Fail-Fast Rule

If any route conflict check fails, the draft is non-deliverable.
Stop and output `Validation Notes -> Blocking Issues` with corrected path proposals.
