# Go-Sphere Makefile Patterns

Use these as starting points, then retain the repository's required tools and specialized targets.

## Single Module

```make
GO ?= go
GOLANGCI_LINT ?= golangci-lint

# Build against the versions in go.mod, not a surrounding go.work.
export GOWORK := off

.DEFAULT_GOAL := check

.PHONY: deps-update tidy tidy-check fmt build test lint check

# GOPRIVATE skips the module proxy, which lags behind freshly pushed tags.
deps-update: export GOPRIVATE := github.com/go-sphere/*
deps-update:
	$(GO) mod tidy
	$(GO) list -m -f '{{if not (or .Main .Indirect .Replace)}}{{.Path}}{{end}}' all | xargs -r $(GO) get -u
	$(GO) mod tidy

tidy:
	$(GO) mod tidy

# Changes nothing: fails if go.mod or go.sum is not tidy.
tidy-check:
	$(GO) mod tidy -diff

fmt:
	$(GOLANGCI_LINT) fmt --no-config --enable gofmt --enable goimports

build:
	$(GO) build ./...

test:
	$(GO) test ./...

lint:
	$(GOLANGCI_LINT) fmt --no-config --enable gofmt --enable goimports --diff
	$(GO) vet ./...
	$(GOLANGCI_LINT) run --no-config

check: tidy-check lint test
```

Export `GOWORK=off` once instead of repeating it per command. Leave the export out of layouts, whose `test` and `build` follow a local `go.work` on purpose.

Add `buf format -w` to `fmt` and `buf lint` to `lint` only when the repository owns Protobuf sources. Add NilAway only where it is an established analyzer and preserve any justified package exclusions.

## Multiple Modules

List modules explicitly and keep each command scoped to its module:

```make
MODULES := . adapter-a adapter-b conformance

# Runs a command in every module and stops at the first failure.
define each
@set -e; for dir in $(MODULES); do \
	echo "==> $$dir: $@"; \
	(cd $$dir && $(1)); \
done
endef

# GOPRIVATE skips the module proxy, which lags behind freshly pushed tags.
deps-update: export GOPRIVATE := github.com/go-sphere/*
deps-update:
	$(call each,$(GO) mod tidy && $(GO) list -m -f '{{if not (or .Main .Indirect .Replace)}}{{.Path}}{{end}}' all | xargs -r $(GO) get -u && $(GO) mod tidy)

test:
	$(call each,$(GO) test ./...)

lint:
	$(call each,$(GOLANGCI_LINT) fmt --no-config --enable gofmt --enable goimports --diff && \
		$(GO) vet ./... && \
		$(GOLANGCI_LINT) run --no-config)
```

Use `each` for `tidy`, `tidy-check`, `fmt` and `build` as well. Join the commands with `&&`, never `;`, so that every failure stops the run, and keep commas out of the argument: `$(call)` splits on them, so put a value with commas in a variable. The subshell prevents one iteration's `cd` from leaking into the next. Run a target directly, without `each`, when not every module has the same role.

If local tests require cross-module replacements, export an existing repository `go.work` for test commands instead of `GOWORK=off`, while leaving dependency operations on `GOWORK=off`.

## Root Batch Dispatcher

The root contract is deliberately narrower than any individual repository:

```make
REPOS ?= \
	repo-a \
	repo-b

COMMON_TARGETS := deps-update tidy fmt test lint check

.DEFAULT_GOAL := help

.PHONY: $(COMMON_TARGETS) help

$(COMMON_TARGETS):
	@set -eu; \
	for repo in $(REPOS); do \
		test -f "$$repo/Makefile" || { echo "missing $$repo/Makefile"; exit 1; }; \
		printf '\n==> %s: %s\n' "$$repo" "$@"; \
		$(MAKE) --no-print-directory -C "$$repo" "$@"; \
	done
```

Keep the list curated so a new repository is an intentional addition. Support focused execution through `make check REPOS="repo-a repo-b"`.

For a bulk Go version editor, require a value matching `major.minor` or `major.minor.patch`, scan only `go.mod` and `go.work`, exclude vendor paths, and use `go mod edit -go` or `go work edit -go` instead of text replacement.

## Specialized Targets

Use these relationships only when they describe the repository:

```make
# Binary or command repository.
build:
	$(GO) build ./...

# Extra gates beyond the ordinary check.
verify: check api-compat

# Generator whose tests consume generated fixture descriptors.
test: testdata
	$(GO) test ./...

# Refresh buf dependencies in buf.lock deliberately; init uses the committed lock.
gen/deps:
	$(BUF_CLI) dep update
	$(BUF_CLI) dep prune

# Layout clean-checkout bootstrap.
init:
	$(GO) mod download
	$(MAKE) install
	$(MAKE) gen/all
	$(GO) mod tidy
	$(MAKE) gen/conf
	$(MAKE) codegen-baseline
```

When generated `api/**` is gitignored and tracked via a digest file (`codegen.sha256`), pair `codegen-baseline` in `init` with `codegen-check` (compare generated `api/**` against the baseline) and `codegen-verify` (regenerate `api/**` with pinned plugins to verify idempotency and baseline).

Do not copy a specialized target into other repositories solely for symmetry.

## CI Patterns

The Makefile remains the command contract; workflow YAML only supplies the environment and selects targets.

```yaml
- uses: actions/setup-go@v7
  with:
    go-version-file: go.mod
    cache-dependency-path: "**/go.sum"
- name: Test
  run: make test
```

For a binary, add an explicit `make build` step. For layouts, use:

```yaml
- name: Generate
  run: make init
- name: Build
  run: make build
- name: Test
  run: make test
```

For a multi-module repository, point `go-version-file` at a module with the highest Go requirement. When only installing a newer CI tool needs toolchain switching:

```yaml
- name: Install fixture tools
  env:
    GOTOOLCHAIN: auto
  run: go install example.com/tool/cmd/tool@v1.2.3
```

Keep that environment override step-scoped so the actual repository continues to test against its declared Go version.
