# Layout Release Checklist

Use this when the change is to a **layout repository itself**, not to a generated project.

- [ ] Shared files (`scripts/**`, CI, `codegen.versions`, deploy scripts) were edited in `workspace/layouts/` of the
      organization and copied with `make layout-sync`, not edited in one layout; `make layout-drift` passes.
- [ ] README capabilities and `make help` output are accurate.
- [ ] `.sphere/layout.json` ownership patterns do not overlap.
- [ ] All derived outputs were regenerated after schema, proto, or Silk/DI changes.
- [ ] `make check` and `make build` pass from a clean checkout.
- [ ] Provider-specific dependencies exist only in provider-specific layouts.
- [ ] Changes that a project notices when it merges are in `content/docs/guides/template-changes.md` of
      `go-sphere.github.io`, not in the README, which every new project gets.
- [ ] No database deletion migration is applied automatically to downstream apps.

A layout repository is a clean-checkout generator, not an ordinary library. Verify from a fresh
clone, because ignored generated files can otherwise mask a missing initialization step.
