# Framework Pack: sphere-dashboard (React + TanStack Query workspace)

For projects made from the `sphere-dashboard` template. Its root `AGENTS.md` is the authority: it has the steps for a new feature and the API facts the generated types get wrong. Read it first; this pack only maps the skill's steps onto it. See [Discovery Wins Over Packs](../conventions-discovery.md#discovery-wins-over-packs).

## Table of Contents
- [Detection Signals](#detection-signals)
- [Files](#files)
- [API Consumption](#api-consumption)
- [Pages](#pages)
- [Route, Menu and Permission](#route-menu-and-permission)
- [Verification](#verification)
- [Anti-patterns](#anti-patterns)

## Detection Signals

A pnpm workspace with `apps/*` and `packages/{client,ui,admin}`, packages named `@sphere/*`, and `@tanstack/react-query` and `react-router` in the app's manifest. Prefer this pack over `react-spa` when both seem to match.

## Files

```
apps/dash/src/api/generated.ts                 # the generated client, not src/api/swagger/Api.ts
apps/dash/src/features/<name>/<Name>sPage.tsx    # the list; pages are named exports
apps/dash/src/features/<name>/<Name>Page.tsx     # one record
apps/dash/src/features/<name>/use<Name>.ts       # its detail query, shared by the two pages that need it
apps/dash/src/features/<name>/<Name>FormPage.tsx # New<Name>Page and Edit<Name>Page around one form
apps/dash/src/routes.tsx                       # one entry per page
apps/dash/src/acl.ts                           # permissions of each role
```

Mirror `features/admins`. Generated pages go in `apps`, never in `packages`.

## API Consumption

`await unwrap(api.xxx())`, with `api` from `src/api` and `unwrap` from `@sphere/client`. It returns the payload inside the envelope and throws `ApiError` with `status`, `code` and `message`. There is no wrapper layer per module: call it in `queryFn` and `mutationFn`.

Entity types are `Entpb<Entity>` in the generated file; re-export the ones a page uses from `src/api/index.ts`. Every field is optional because the server leaves out zero values.

## Pages

| Need | Use |
|---|---|
| List | `usePagedList(["<name>"], load)`, spread into `DataTable` |
| Empty list | `EmptyState` with an icon, a title and the create button, passed as `empty` to `DataTable` |
| Page number | `usePagedList` hands `page` and `page_size` to `load` as the API wants them |
| One record | A page at `/<name>/:id` with `BackLink`, `QueryView`, and a `Panel` with `Facts` |
| Create and edit | Pages at `/<name>/new` and `/<name>/:id/edit` around one uncontrolled form in `FormCard`; `QueryView fresh` for the edit page |
| Way back to the list | `BackLink`, and `navigate(listPath("/<name>"))` after a deletion; both keep the page number |
| Unsaved changes | `FormCard` asks by itself; pass it `saving` and navigate inside `onSuccess` |
| Mutation | `useMutation`, then `invalidateQueries`. Its error becomes a toast by itself |
| Destructive action | `ConfirmButton` |
| Numbers and charts | `StatStrip`, `Panel` and `BarChart`, as in `features/overview` |
| Filter with a few choices | `Segmented` |
| Timestamps | `formatTime` |
| Stream | `readSSE`, as in `features/logs` |

Load the record by id on its page instead of passing the row along: the page can be opened by its address. UI text is English unless the project has changed it.

## Route, Menu and Permission

Add one entry to `pages` in `routes.tsx` with `path`, `title`, `group`, `icon`, `permission` and `load`. It creates the route, the menu entry and the permission check. The detail and form pages go in its `children` by relative path and share all three. Use a `Permission` that exists in `acl.ts`; the table there mirrors `initDefaultRolesACL` in the backend, so a new one needs both sides. Gate single controls with `<Can>`.

## Verification

`pnpm check` and `pnpm build` in the workspace root.

## Anti-patterns

- Adding a state, form, validation, table or chart library.
- A detail or a form in a dialog. Dialogs only ask for a confirmation.
- Changing the wiring in `main.tsx` for a feature. `createAdminApp` owns login, guards and routing.
- Calling `fetch` for the API: it bypasses the shared token refresh and can log the user out.
- Handling a mutation error with a second toast.
- Trusting the generated type of a proto `bytes` or `Struct` field.
- Importing generated code in `packages`.
