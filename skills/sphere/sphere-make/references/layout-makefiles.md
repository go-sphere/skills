# Make Files of Layouts and Their Projects

For the layout repositories, and for projects made from one that has `scripts/make/`.

## Structure

The root `Makefile` includes the shared files and keeps what depends on the project:

```make
# Defaults of the shared files that this project replaces.
DOCKER_IMAGE := registry.example.com/my-app:$(shell git rev-parse --short HEAD)

include scripts/make/common.mk
include scripts/make/build.mk
include scripts/make/codegen.mk
include scripts/make/dev.mk

.PHONY: clean gen/proto gen/all seed

gen/all: clean gen/proto gen/wire fmt ## Generate all code
	$(MAKE) tidy

seed: ## Load the example data
	$(INTERNAL_TOOLS) ./cmd/tools/seed
```

- `common.mk` comes first: make expands prerequisites and conditions while it reads them, so their variables must exist by then.
- A variable is set above the includes because the shared files use `?=`. A `?=` below them has no effect.
- `make help` reads every included file, so give each public target a `## description` on its first line.
- The files are in `scripts/`, not `devops/`: `.dockerignore` leaves `devops/` out, and `make build/docker` runs make inside the image.
- `dashboard.mk` and `deploy.mk` exist only in the layouts with a dashboard. A project without one can delete the file with its include line.

`make init`, in `dev.mk`, prepares a clean checkout: it installs the tools, generates everything, writes the config, and records the baseline.

When generated `api/**` is gitignored and tracked via a digest file (`codegen.sha256`), pair `codegen-baseline` in `init` with `codegen-check` (compare generated `api/**` against the baseline) and `codegen-verify` (regenerate `api/**` with pinned plugins to verify idempotency and baseline).

## CI

```yaml
# The installed tools change only with their versions and with Go. `id: go` is on setup-go.
- name: Cache tools
  id: tools
  uses: actions/cache@v6
  with:
    path: ~/go/bin
    key: tools-${{ runner.os }}-${{ runner.arch }}-go${{ steps.go.outputs.go-version }}-${{ hashFiles('codegen.versions', 'scripts/make/dev.mk') }}
# Not `make init`: it records codegen.sha256 again and hides the drift.
- name: Install tools
  if: steps.tools.outputs.cache-hit != 'true'
  run: make install
- name: Generate
  run: make gen/all
- name: Check generated code baseline
  run: make codegen-check
- name: Lint
  run: make lint
- name: Build
  run: make build
- name: Test
  run: make test
```
