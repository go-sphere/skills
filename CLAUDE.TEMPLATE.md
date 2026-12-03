# CLAUDE.md

Default agent guidelines for a go-sphere project. Copy this file to the project root as
`CLAUDE.md` (or `AGENTS.md` for Codex and OpenCode), then fill in the project-specific
section at the bottom.

The behavioral rules are adapted from
[andrej-karpathy-skills](https://github.com/forrestchang/andrej-karpathy-skills).

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Go Coding Rules

**Defend where the risk is real, validate at the boundary, abstract only when it pays.**

- **No over-defense.** Handle risk from the current requirements, the input contract, and the
  real call paths. Do not add fallbacks, retries, locks, or concurrency for imagined scenarios.
  Before adding an extra defense, state its trigger condition, risk evidence, and complexity
  cost, and get the user's approval. Necessary error handling, resource release, and
  concurrency safety are always kept.
- **Validate at the boundary, trust the contract inside.** Validate external input once, where
  it enters trusted business logic. Inside, pass guarantees through explicit types and function
  contracts. Do not re-check, layer by layer, a condition that is already guaranteed and has not
  changed. Validate business constraints a type cannot express explicitly. Re-validate when
  state changes or data crosses a new trust boundary.
- **No premature abstraction.** Implement simple, single-use logic where it is used. Extract a
  function or introduce an abstraction only when it clearly improves readability, removes real
  duplication, or isolates a real dependency. Do not add helpers, interfaces, generics, or
  layers for imagined reuse or extension.
- **Explicit errors, simple flow.** Report ordinary failure through `error`. Check every error
  and return early to keep nesting shallow. Never swallow an error. Never use `panic`/`recover`
  in place of ordinary error handling. Never drop a necessary `if err != nil`. Keep logic that
  one function expresses clearly in one function; split by responsibility only when it is complex.

To audit existing code against these rules, use the `go-simplify` skill.

## 4. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 5. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

## 6. go-sphere Conventions

- Never edit generated code by hand (`*.pb.go`, ent output, swagger, generated TypeScript
  clients). Change the `.proto` or ent schema and re-run the project's generate target.
- Respect `.sphere/layout.json` ownership rules: files the layout owns are changed through
  the layout sync flow, not ad hoc.
- Run the project's own gates (`make test`, `make lint`, `make check`) before calling work
  done. Read the `Makefile` for fixture and generation targets.
- Do not run commands with outside side effects (publishing, tagging, pushing, deploying)
  without explicit approval.

## 7. Project-Specific Instructions

<!-- Replace this section: build and test commands, directory map, domain terms, and any
     rule that overrides the guidelines above. -->

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.
