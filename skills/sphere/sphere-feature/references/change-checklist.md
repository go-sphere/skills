# Delivery Checklist

Check each item before you report. If one fails, output `Blocking Issues` and a fix plan.

## All Workflows

- [ ] The report names the layout variant and the workflow.
- [ ] Every edited path has its ownership class. Every `layout_owned` or `mixed` edit has a reason.
- [ ] `mixed` files still have both the layout wiring and the project additions.
- [ ] New product code is in `project_owned` paths.
- [ ] No generated file was edited by hand, and tracked generated files show no unexplained change.
- [ ] Business errors are in the owning service's proto, unless several services share them.
- [ ] The reuse catalog was checked, and the decision is in the report.
- [ ] The layout already declares every capability you used. No provider SDK was added to one that does not.
- [ ] `make test` and `make check` pass. `make build` passes when the project ships a binary.
- [ ] Compatibility impact and remaining risks are in the report.

## By Workflow

| Workflow | Also check |
|----------|------------|
| Contract-first | `make gen/proto` ran; service, DAO, and render use the new code; `make gen/docs` ran if HTTP changed; route prefixes do not collide |
| Schema-first | The entity is in `cmd/tools/gen/entcrud/main.go`; `WithIgnoreFields` covers timestamps, soft delete, and secrets; queries match the indexes and avoid N+1; the report names any migration the startup does not do |
| Service-only | Proto and schema are unchanged; permission, transaction, and idempotency were checked |

## Common Blocking Issues

| Issue | Fix |
|-------|-----|
| Schema changed, bind and map did not | Register the entity in `cmd/tools/gen/entcrud/main.go` |
| Generated changes are not used | Update service, DAO, and render |
| A response exposes a sensitive field | Mark it `Sensitive()` in the Ent schema and regenerate, or clear it in render. `WithIgnoreFields` only stops requests from setting it |
| Product logic is in a `layout_owned` file | Move it to a `project_owned` path |
| Bot code was added to a layout without it | Use the Telegram layout, or keep it in project-owned paths with its own proto contract |
| Ent guidance was applied to the simple or bun layout | Read the layout capabilities again; those layouts have no Ent layer |
