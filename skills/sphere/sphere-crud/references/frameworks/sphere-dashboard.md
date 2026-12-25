# Framework Pack: sphere-dashboard (React + TanStack Query workspace)

For projects made from the `sphere-dashboard` template. Its root `AGENTS.md` is the authority: it travels with the code, so it describes the parts this project really has. **Read it in full before generating.** When the project has `.agents/skills/add-page/SKILL.md`, follow that for the order of the work and its checks. This pack only maps the skill's steps onto `AGENTS.md` and repeats none of its lists. See [Discovery Wins Over Packs](../conventions-discovery.md#discovery-wins-over-packs).

## Table of Contents
- [Detection Signals](#detection-signals)
- [Where Things Go](#where-things-go)
- [Steps](#steps)
- [Verification](#verification)
- [Anti-patterns](#anti-patterns)

## Detection Signals

A pnpm workspace with `apps/*` and `packages/{client,ui,admin}`, packages named `@sphere/*`, and `@tanstack/react-query` and `react-router` in the app's manifest. Prefer this pack over `react-spa` when both seem to match.

## Where Things Go

```
apps/dash/src/api/generated.ts            # the generated client, not src/api/swagger/Api.ts
apps/dash/src/api/index.ts                # api, and the entity types that pages use
apps/dash/src/features/<name>/<name>.tsx  # a createCrud, or <Name>Page.tsx files by hand
apps/dash/src/routes.tsx                  # one entry makes route, menu and permission check; folders hold several
apps/dash/src/acl.ts                      # the permissions a page can ask for
```

Generated pages go in `apps/dash`, never in `packages`, which the project replaces when it merges a newer version, and never in `apps/playground`, which only holds the examples.

## Steps

| Step of the skill | Here |
|---|---|
| Convention Report | `AGENTS.md` answers it. Confirm it with one existing feature: `features/key-values`, or `features/admins` for pages by hand |
| API consumption | `await unwrap(api.xxx())`. Entities are `Entpb<Entity>`, and every field is optional |
| Capability matrix | The methods found become `api` of a `createCrud`; leave out the missing ones and their controls disappear. List parameters become `filters` and `sortBy` |
| `pageMode` crud | `createCrud` and `crudPages`. By hand when `AGENTS.md` says so, or when `packages/admin` has no `createCrud` yet |
| `pageMode` dashboard | `StatStrip`, `Panel` and `BarChart`, as in `features/overview` |
| Action endpoints | `rowActions` of `createCrud`, or `RowActions` and `ConfirmButton` |
| Permission | One that exists in `acl.ts`, or `null` for every logged-in user. A new one needs `Permissions`, `Roles` and a route group in the backend too. In an older project `acl.ts` maps roles to permissions |

Write UI text in the language of the existing pages. `locale` in `main.tsx` sets that of `packages`; without it, it is English.

## Verification

`pnpm check` and `pnpm build` in the workspace root.

## Anti-patterns

- Writing by hand what `createCrud` or a part of `@sphere/admin` covers, or adding an option to `createCrud` for one feature.
- Adding a state, form, table, chart, HTTP or hooks library.
- Calling `fetch`, or an HTTP library, for the API: it bypasses the shared token refresh and can log the user out.
- Changing `main.tsx` for a feature, or importing generated code in `packages`.
- Trusting the generated type of a proto `bytes` field; `AGENTS.md` says where it is wrong and how to correct it.
