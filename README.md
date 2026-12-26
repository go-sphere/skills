# go-sphere skills

Agent skills for the go-sphere ecosystem: requirement and spec writing, go-sphere
scaffold delivery, Go test and documentation engineering, and multi-agent
orchestration. Each skill is a directory under `skills/<group>/` with a `SKILL.md` that
coding agents can load on demand.

The repository URL is `https://github.com/go-sphere/skills`.

## Installation

```bash
# Install every skill
npx skills add https://github.com/go-sphere/skills

# Install selected skills
npx skills add https://github.com/go-sphere/skills \
  --skill sphere-ent \
  --skill sphere-api \
  --skill sphere-feature
```

Re-run the command to refresh installed skills from this repository.

Invoke a skill by name, for example:

```text
Use the sphere-api skill to generate API definitions
```

or with `/<skill-name>` where the agent supports slash invocation.

## Skill Names

Names are short so they are quick to type as `/<name>`. The prefix tells you what a skill
assumes:

| Pattern | Assumes | Skills |
|---------|---------|--------|
| `sphere-*` | a go-sphere scaffold project | `sphere-feature`, `sphere-api`, `sphere-ent`, `sphere-protent`, `sphere-crud`, `sphere-sync`, `sphere-make` |
| `go-*` | any Go repository | `go-test`, `go-doc`, `go-simplify`, `go-migrate` |
| no prefix | nothing; general purpose | `sphere`, `interview-me`, `prd`, `spec`, `improve`, `review-loop`, `delegate`, `rex-desktop` |

In this repository the skills are grouped by directory: `skills/sphere/` (the `sphere` router and
`sphere-*`), `skills/go/` (`go-*`), `skills/planning/` (`interview-me`, `prd`, `spec`, `improve`,
`review-loop`), and `skills/agent/` (`delegate`, `rex-desktop`). Each group is also a plugin in
[.claude-plugin/marketplace.json](.claude-plugin/marketplace.json), which is what makes the
`npx skills add` picker show the skills in groups. Groups exist only in the repository and the picker:
`npx skills add` installs every skill flat under its own name, so `--skill <name>` and `/<name>`
do not change. Copying or linking this repository straight into an agent's skills directory does
not work, because agents look only one directory deep.

## Choosing a Skill

Not sure which skill to use? Run `/sphere`, or ask the agent to use the `sphere` skill. It routes
the task to one skill and names the next one when that skill finishes. The stage order and the
full map live in [skills/sphere/sphere/SKILL.md](skills/sphere/sphere/SKILL.md), and `tests/run-tests.sh`
keeps that map in sync with the skills in this repository.

The go-sphere delivery lifecycle runs `interview-me` → `prd` → `spec` → `sphere-ent` or
`sphere-protent` / `sphere-api` → `sphere-feature` → `sphere-crud`. Each skill's `## Related Skills` block names its
upstream, downstream, boundary, and companion skills, so finished work moves to the next stage
without re-classifying from scratch.

## Bundled Skills

### Entry point

- `sphere` routes a task to the right skill in lifecycle order and carries the stage-handoff rules.

### go-sphere projects (`sphere-*`)

- `sphere-feature` handles end-to-end scaffold feature delivery across proto, schema, bind/map, and service layers, including completing service methods and SSE producers from generated interfaces.
- `sphere-api` designs scaffold-safe proto3 + HTTP contracts.
- `sphere-ent` converts approved designs into Ent schema files.
- `sphere-protent` writes tables as proto messages for [protent](https://github.com/go-sphere/protent), their migrations, and services on the generated client. The `orm` layout uses it.
- `sphere-crud` generates admin pages and route registration from a sphere-generated TypeScript swagger client, following the project's own framework conventions.
- `sphere-sync` updates a generated project to a newer layout revision, resolves layout drift, and adopts pre-contract projects into the `.sphere/layout.lock.json` model.
- `sphere-make` standardizes common Make targets, root batch orchestration, and Make-driven CI without flattening multi-module, generator, or layout-specific behavior.

### Go engineering (`go-*`)

- `go-test` audits, repairs, and writes behavior-focused Go tests, reusable interface contract suites, and justified golden tests.
- `go-doc` writes self-contained Go API comments and verified usage examples so consumers and AI agents can get started through `go doc`.
- `go-simplify` audits Go code against four coding rules (no over-defense, validate at the boundary, no premature abstraction, explicit errors with simple flow) for over-design, over-optimization, over-defensive checks, and error-flow excess, then applies behavior-neutral cleanups against a green test baseline while never breaking the exported API.
- `go-migrate` migrates a legacy or foreign-language codebase to idiomatic Go on the latest stable release, proving behavior parity with a differential A/B harness and recording telemetry, benchmarks, Go PGO results, and an HTML infographic.
### Requirements and planning

- `interview-me` deeply interviews the user through a decision tree until reaching shared technical and product consensus.
- `prd` turns agreed direction into a high-quality PRD.
- `spec` produces implementation-ready specifications.
- `improve` audits a codebase read-only and writes self-contained implementation plans with verification gates for cheaper agents to execute. It can dispatch an executor through `delegate`, review the diff, and keep the plan backlog current. Adapted from [shadcn/improve](https://github.com/shadcn/improve) (MIT).
- `review-loop` reviews code in any language, whether a diff, named paths, or a whole repository, with one or several agents, merges the findings into a checklist the user approves by ticking boxes, fixes only the ticked items, and verifies them independently, keeping every artifact under `code_review/<feature>/`. It carries a Go reference for Go repositories. Adapted from [vikingmute/review-forge](https://github.com/vikingmute/review-forge); see its `NOTICE.md`.

### Agent orchestration

- `delegate` runs one task headless in claude, codex, kimi, agy, or pi, returns a structured result, resumes the session, and owns every agent-specific flag and executable lookup.
- `rex-desktop` coordinates several live agents as workers in Rex floating panes: spawn, wait until done, follow up, and verify. It launches agents through `delegate`.

## Default CLAUDE.md

[CLAUDE.TEMPLATE.md](CLAUDE.TEMPLATE.md) is a starting `CLAUDE.md` for a go-sphere
project: general coding-behavior guidelines, Go coding rules, and go-sphere conventions. Copy it to the
project root as `CLAUDE.md` (or `AGENTS.md`) and fill in the project-specific section.

## Tech Stack

- Backend framework: [go-sphere](https://github.com/go-sphere)
- ORM: [ent](https://entgo.io/) ([protent](https://github.com/go-sphere/protent) in the `orm` layout)
- Protocol: Protocol Buffers (proto3)
- Frontend: [sphere-admin](https://github.com/go-sphere/sphere-admin) (React) or Vue 3 + Element Plus (pure-admin-thin); the frontend generator follows whatever framework a project actually uses
- Code generation: `protoc-gen-sphere`, `protoc-gen-sphere-binding`, `protoc-gen-sphere-errors`, and `protoc-gen-route` (Telegram layout only)
- Project layouts: `standard`, `simple`, `orm`, `telegram` — created by `sphere-cli create --layout`, each carrying `.sphere/layout.json` ownership rules

## Progressive Loading

Every bundled skill is written for staged disclosure, so an agent reads only what the
current decision needs:

- The `description` is the only part always in context. It stays under 400 characters and
  names the neighbouring skill it should not be used for.
- `SKILL.md` stays under 150 lines: inputs, a numbered path, the reference map, the rules,
  and the output contract.
- Detail lives in `references/*.md`, each under 200 lines and each introduced exactly once,
  in that skill's `## Reference Map` table, with the condition that makes it worth reading.

`tests/run-tests.sh` enforces these budgets, and fails when a reference file is orphaned
from its skill's Reference Map.

## Authoring and Documentation

- [references/skill-authoring.md](references/skill-authoring.md) — the authoring contract for
  skills in this repository: size budgets, description formula, section order, and the
  plain-language rules that keep skills readable for smaller models.
- [docs/archive/](docs/archive/README.md) — historical workflow and prompt guides written for
  an earlier, larger skill pipeline. Not maintained.

## Contributing

Issues and pull requests are welcome. [evals/](evals/README.md) holds real tasks for checking a changed skill. With
the layout checkouts next to this repository, the tests also check that the Make targets and paths named
in the sphere skills exist. Run `bash tests/run-tests.sh` before opening a
pull request.

## License

**skills** is released under the MIT license. [See LICENSE](LICENSE) for details.
