---
name: go-simplify
description: Audit and safely simplify Go code for over-design, over-optimization, and over-defensive coding, then apply behavior-neutral cleanups that never break the exported API or the tests. Use when asked to simplify, slim down, or review Go code for leanness, over-engineering, or dead defensive checks — including 精简, 过度设计, 过度优化, 过度防御, 提前抽象, 死代码清理. Not for test content — that is `go-test`.
---

# Go Simplify

Audit a Go codebase against four coding rules (R1–R4) for four classes of excess — **over-design**, **over-optimization**, **over-defensive coding**, and **error-flow excess** — and safely slim it down. Two deliverables: the applied behavior-neutral cleanups, and a written list of findings deliberately left alone.

## Rules (non-negotiable, in this order)

1. **Never break the exported API.** Change unexported internals only; even a dead exported symbol goes into the report, not the diff. If the repository ships a check such as `make api-compat`, it must run before you finish.
2. **Satisfy the tests.** The test suite is this skill's safety net, not an obstacle — see "Test-vetoed findings" below.
3. **Zero behavior change.** That includes behavior on invalid input: turning code that silently ignores a nil option into code that panics is a bug you introduced.
4. **A scan result is a hypothesis, not a fact.** Every "dead code" claim produced by a subagent or a first-pass scan must be verified by reading the source yourself, one finding at a time, before you touch anything. In practice roughly 5% of "dead code" claims are wrong.
5. **Never add a defense while simplifying.** When a check, retry, lock, or fallback looks missing, report its trigger condition, risk evidence, and complexity cost, and leave the decision to the user (R1).
6. **Never remove a rule's floor.** Necessary error handling, resource release, concurrency safety, boundary validation, and every necessary `if err != nil` stay, however redundant they look.

## Test-vetoed Findings

A failing test means the "dead code" claim was wrong. Roll that change back immediately, record it
in the legitimate-defense list, and move on. Never adjust the test to accommodate the cleanup. Two
worked cases are in `references/review-guardrails.md`; read them before deleting any unexported
identifier.

## Judgment Criteria

The four coding rules are the standard: R1 no over-defense, R2 validate at the boundary and trust the contract inside, R3 no premature abstraction, R4 explicit errors and simple flow. Tag every finding with its class and its rule. What separates the classes:

- **Over-design (R3)**: structural cost paid for requirements that do not exist (injection points nobody injects, empty files reserved for the future, single-use helpers, interfaces with one implementation, generics with one instantiation, sentinel values behaviorally identical to the zero value).
- **Over-optimization (no rule; no benchmark)**: complexity with no measurement behind it (wrong capacity hints, reuse tricks on cold paths, eager allocation that could be lazy). It has a mirror image: **failing to be lazy when laziness is possible** is also overpaying.
- **Over-defensive coding (R1, R2)**: checks, fallbacks, retries, or locks against states that cannot occur (nil under a paired-lock protocol, index bounds on a range index, the same validation repeated at every layer, retries around a deterministic call).
- **Error-flow excess (R4)**: nesting that early returns flatten, and one function split into single-use fragments. Swallowed errors and `panic`/`recover` used as control flow violate R4 too, but fixing them changes behavior: report only.

Misclassifying a finding is not the problem. Being unsure **whether to delete it** is — when in doubt, put it under "report only".

## Reference Map

| Read | When |
|------|------|
| [references/coding-rules.md](references/coding-rules.md) | Always, before scanning — the four rules, their floors, the rule-to-pattern map, and the R1–R4 patterns |
| [references/patterns.md](references/patterns.md) | Always, before scanning — the detection catalog for over-design, over-optimization, and over-defense |
| [references/review-guardrails.md](references/review-guardrails.md) | Before editing any match — the pitfall checklist and the legitimate-defense whitelist |

## Steps

### Step 1: Establish a green baseline

Run the full test suite first and confirm it passes. Record the result. If the baseline is not green, stop simplifying and report the baseline failure instead.

### Step 2: Scan by module, in parallel

For large repositories (more than ~50 Go files), dispatch several read-only exploration agents grouped by module (for example core/log/cache/server/storage). Give every agent the same rules and pattern lists (`coding-rules.md` and `patterns.md`) and require it to report only findings whose surrounding context it actually read:

```
file:line | code excerpt (2-5 lines) | class (design/optimization/defense/error-flow) | rule (R1-R4 or none) | why it is excess | does the change touch the exported API
```

For small repositories, scan directly yourself. Before scanning, read `coding-rules.md` and `patterns.md`. Do not report anything on the **legitimate-defense whitelist** in `review-guardrails.md` — code that looks excessive but carries a real reachable path or is a rule's floor.

### Step 3: Verify every finding yourself (core step, never skipped)

For each candidate finding, complete four checks before editing:

1. **Prove the invariant.** Read the surrounding code and find the construct that makes the check dead: a paired assignment under the same mutex, a unique construction site, a range-index bound. No proof, no change.
2. **Grep the identifier across the whole repository**, including `*_test.go`.
3. **Check whether a test pins the behavior.** Be suspicious when a test name or comment mentions "fallback", "pins", or "uninitialized" — that is often deliberate functionality.
4. **Read the comment next to the code.** Defenses that explain a reachable path ("third-party impls can return zero", "prevents aliasing") are almost always legitimate. Do not report them.

### Step 4: Sort into three buckets

- **Change now**: unexported, proven dead or a provably equivalent simplification, and not referenced by tests.
- **Report only**: speculative surface on the exported API (interfaces, constructors, sentinel errors nobody uses) — list them as deprecation candidates for the next major version; do not delete them. Rule violations whose fix changes behavior also go here: swallowed errors, `panic`/`recover` as control flow, missing boundary validation, and lock or retry removals without a full caller proof.
- **Keep**: legitimate defenses that survived verification, and every rule's floor. They go into the "deliberately untouched" section of the final report with their rationale.

### Step 5: Edit in small batches, verify immediately

Edit package by package in small batches and run that package's tests after each batch. When a change breaks a test, roll back only that change (`git checkout -- <file>`, or the reverse edit). Never adjust the test to accommodate the cleanup. (When a test merely names an identifier you removed and the change is semantically equivalent, rolling back is still the safer call.)

### Step 6: Run the full gate

- `go build ./...`
- `go test ./...`
- Add `go test -race` for files that touch concurrency (lifecycle, locks, channels)
- `make lint` or the equivalent (including nilaway / staticcheck-class tools, since lazy-allocation and nil-handling rewrites can trip static analysis)
- The api-compat script, if the repository has one

## Output

The report must contain all three parts:

1. **What changed**, grouped by the four classes, each entry with file:line, its rule (R1–R4), and a one-line reason.
2. **Deliberately untouched**: legitimate defenses, rule floors, exported-surface debt, and behavior-changing rule violations, each with its rationale. A defense you believe is missing appears here with its trigger condition, risk evidence, and complexity cost (R1). This list is what stops a future reader (or a future you) from damaging the same code again.
3. **Verification evidence**: the actual outcomes of the build, test, race, lint, and api-compat runs.

## Related Skills

- Upstream — none; this skill applies after any implementation, or directly to an existing Go module. The test suite is the safety net, so run `go-test` first when that suite is unreliable or AI-generated.
- Downstream — none; the applied cleanups and the three-part report are the deliverable.
- Boundary — use `go-test` for test content, assertions, and coverage; this skill owns production-code simplification and never edits tests to make a cleanup pass. Use `sphere-feature` for feature delivery and `sphere-make` for the Make targets it gates on.
- Companion — `go-test` when a "dead code" finding needs a pinning test before removal; if it is unavailable, record the finding under "report only" instead of deleting.
- If a referenced skill is not installed in this session, name it in the handoff message and continue with the current artifact; do not stall.
