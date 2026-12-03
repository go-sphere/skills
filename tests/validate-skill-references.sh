#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SKILLS_DIR="$ROOT_DIR/skills"

fail() {
  echo "[FAIL] $1" >&2
  exit 1
}

pass() {
  echo "[PASS] $1"
}

display_path() {
  local path="$1"
  echo "${path#"$ROOT_DIR"/}"
}

# Names that may appear in backticks inside a Related Skills block without being skills.
NON_SKILL_REFERENCES=" vueuse-functions go-sphere rex "
STALE_NAMES=(
  ent-schema-generator pure-admin-crud-generator
  using-sphere-workflow project-intake ux-analyst spec-diff-pipeline db-schema-designer
  ent-seed-sql-generator protoc-plugin-engineering proto-service-generator
  go-test-engineering migrate-to-golang spec-writer sphere-feature-workflow sphere-layout-sync
  ent-schema-implementer proto-api-generator frontend-crud-generator go-sphere-makefiles
  # A bare "godoc" is also the Go documentation convention, so only the backticked skill name is stale.
  '`godoc`'
)

# Print the lines of a `## Heading` section, stopping at the next `## ` heading.
section() {
  local file="$1"
  local heading="$2"
  awk -v heading="$heading" '
    $0 == heading { inside = 1; next }
    inside && /^## / { exit }
    inside { print }
  ' "$file"
}

# Print the directory of the named skill, searching every group.
skill_dir() {
  local dir
  for dir in "$SKILLS_DIR"/*/"$1"; do
    if [ -f "$dir/SKILL.md" ]; then
      printf '%s\n' "$dir"
      return 0
    fi
  done
  return 1
}

# A backticked token is a valid skill reference when a real skill directory exists.
resolve_token() {
  local token="$1"
  case "$NON_SKILL_REFERENCES" in
    *" $token "*) return 0 ;;
  esac
  skill_dir "$token" >/dev/null
}

# 1. Skill inventory: each skill lives at skills/<group>/<name>/SKILL.md with a matching frontmatter name.
# A group directory must not hold a SKILL.md: the skills installer stops descending at the first one it finds.
for file in "$SKILLS_DIR/SKILL.md" "$SKILLS_DIR"/*/SKILL.md; do
  [ ! -e "$file" ] || fail "group directory holds a SKILL.md, which hides its skills from the installer: $(display_path "$file")"
done

skill_dirs=()
while IFS= read -r dir; do
  file="$dir/SKILL.md"
  [ -f "$file" ] || fail "missing SKILL.md for skill: $(display_path "$dir")"
  name="$(basename "$dir")"
  grep -Eq "^name:[[:space:]]*$name[[:space:]]*$" "$file" ||
    fail "frontmatter name does not match directory name: $(display_path "$file")"
  skill_dirs+=("$name")
done < <(find "$SKILLS_DIR" -mindepth 2 -maxdepth 2 -type d | sort)

[ "${#skill_dirs[@]}" -eq 18 ] || fail "expected 18 skill directories, found ${#skill_dirs[@]}"

# The installer flattens groups into one directory per name, so names must be unique across groups.
duplicates="$(printf '%s\n' "${skill_dirs[@]}" | sort | uniq -d)"
[ -z "$duplicates" ] || fail "skill names repeat across groups: $duplicates"

skill_md_count="$(find "$SKILLS_DIR" -name SKILL.md | wc -l | tr -d '[:space:]')"
[ "$skill_md_count" -eq "${#skill_dirs[@]}" ] ||
  fail "found $skill_md_count SKILL.md files for ${#skill_dirs[@]} skills; a SKILL.md sits outside skills/<group>/<name>/"
pass "found ${#skill_dirs[@]} skills, each with a matching frontmatter name"

# 1a. .claude-plugin/marketplace.json is what groups skills in the `npx skills add` picker.
# Each plugin is one group: it is named after its directory and lists that directory's skills, every skill exactly once.
python3 -I - "$ROOT_DIR" "${skill_dirs[@]}" <<'PY' || fail "marketplace.json does not match the skills/<group>/<name> layout"
import json, pathlib, sys

root = pathlib.Path(sys.argv[1])
skills = sys.argv[2:]
manifest = json.loads((root / ".claude-plugin" / "marketplace.json").read_text())
listed = []
ok = True
for plugin in manifest.get("plugins", []):
    name = plugin.get("name", "")
    for path in plugin.get("skills", []):
        parts = path.split("/")
        if len(parts) != 4 or parts[:2] != [".", "skills"] or parts[2] != name:
            print(f"[FAIL] plugin {name!r} lists {path!r}; expected ./skills/{name}/<skill>", file=sys.stderr)
            ok = False
        elif not (root / path / "SKILL.md").is_file():
            print(f"[FAIL] plugin {name!r} lists {path!r}, which has no SKILL.md", file=sys.stderr)
            ok = False
        listed.append(parts[-1])
for skill in sorted(set(skills) | set(listed)):
    count = listed.count(skill)
    if count != 1:
        print(f"[FAIL] skill {skill!r} is listed {count} times in marketplace.json plugins", file=sys.stderr)
        ok = False
sys.exit(0 if ok else 1)
PY
pass "marketplace.json lists every skill once, in the plugin named after its group"

# 1b. The sphere router's Workflow Map must cover every other skill and name only real ones.
ROUTER="$SKILLS_DIR/sphere/sphere/SKILL.md"
map_names="$(section "$ROUTER" "## Workflow Map" | grep -oE '^- `[a-z0-9-]+`' | sed -E 's/^- `(.*)`$/\1/' | sort -u)"
[ -n "$map_names" ] || fail "router Workflow Map lists no skills"

while IFS= read -r name; do
  [ -n "$name" ] || continue
  if [ "$name" = "sphere" ]; then
    fail "router Workflow Map must not list the router itself"
  fi
  resolve_token "$name" || fail "router Workflow Map names an unknown skill: $name"
done <<<"$map_names"

for name in "${skill_dirs[@]}"; do
  if [ "$name" = "sphere" ]; then
    continue
  fi
  printf '%s\n' "$map_names" | grep -Fxq "$name" || fail "router Workflow Map omits skill: $name"
done
pass "router Workflow Map covers all $((${#skill_dirs[@]} - 1)) other skills and names only real ones"

# 1c. The router carries the stage-handoff contract that every Related Skills block relies on.
grep -q '^## Stage Handoffs$' "$ROUTER" || fail "router is missing the '## Stage Handoffs' section"
section "$ROUTER" "## Stage Handoffs" | grep -q "do not stall" ||
  fail "router Stage Handoffs section is missing the do-not-stall rule"
pass "router carries the Stage Handoffs contract"

# 2. Every skill carries a complete Related Skills block.
for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  block="$(section "$file" "## Related Skills")"
  [ -n "$block" ] || fail "missing '## Related Skills' section: $(display_path "$file")"
  for label in Upstream Downstream Boundary Companion; do
    printf '%s\n' "$block" | grep -q "^- $label" ||
      fail "Related Skills block is missing the '$label' bullet: $(display_path "$file")"
  done
  printf '%s\n' "$block" | grep -q "not installed" ||
    fail "Related Skills block is missing the not-installed fallback: $(display_path "$file")"
done
pass "every skill has a Related Skills block with Upstream, Downstream, Boundary, Companion, and a fallback"

# 3. Every skill named inside a Related Skills block must exist.
for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  while IFS= read -r token; do
    [ -n "$token" ] || continue
    resolve_token "$token" || fail "Related Skills names an unknown skill '$token': $(display_path "$file")"
  done < <(section "$file" "## Related Skills" | grep -oE '`[a-z][a-z0-9-]*`' | tr -d '`' | sort -u)
done
pass "every skill named in a Related Skills block resolves to a real skill"

# 4. Description boundary clauses must point at real skills.
for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  while IFS= read -r token; do
    [ -n "$token" ] || continue
    resolve_token "$token" || fail "description boundary clause names an unknown skill '$token': $(display_path "$file")"
  done < <(grep -oE 'that is `[a-z0-9-]+`' "$file" | grep -oE '`[a-z0-9-]+`' | tr -d '`' | sort -u)
done
pass "every description boundary clause points at a real skill"

# 5. Known-renamed skill names must not survive anywhere.
for stale in "${STALE_NAMES[@]}"; do
  hits="$(grep -rn --exclude="$(basename "$0")" --exclude-dir=archive "$stale" \
    "$SKILLS_DIR" "$ROOT_DIR/references" "$ROOT_DIR/docs" \
    "$ROOT_DIR/README.md" "$ROOT_DIR/tests" 2>/dev/null || true)"
  [ -z "$hits" ] || fail "stale skill name '$stale' is still referenced:
$hits"
done
pass "no stale skill names remain"

# 5a. APIs removed or whose use is now wrong at the current sphere / plugin HEAD
# must not be taught to agents.
STALE_API_PATTERNS=(
  'WithLoggerInit'
  'return httpx.ParseError('
  'default `httpx.ParseError` fallback'
  'with `httpx.NewError`'
  'entgo.io/contrib/entproto'
  'labstack/echox'
)
for pattern in "${STALE_API_PATTERNS[@]}"; do
  hits="$(grep -rnF -- "$pattern" "$SKILLS_DIR" "$ROOT_DIR/references" 2>/dev/null || true)"
  [ -z "$hits" ] || fail "stale API '$pattern' is still referenced:
$hits"
done
pass "no stale API references remain"

# 6. Every reference link inside a SKILL.md must resolve to an existing file.
for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  while IFS= read -r link; do
    [ -n "$link" ] || continue
    target="${link%%#*}"
    [ -f "$(skill_dir "$name")/$target" ] ||
      fail "SKILL.md links a missing reference file: $(display_path "$file") -> $link"
  done < <(grep -oE '\]\(references/[^)#]+\.md' "$file" | sed -E 's/^\]\(//')
done
pass "every SKILL.md reference link resolves to a file"

# 7. Framework packs must be linked from their skill's SKILL.md, and linked packs must exist.
pack_count=0
for name in "${skill_dirs[@]}"; do
  pack_dir="$(skill_dir "$name")/references/frameworks"
  [ -d "$pack_dir" ] || continue
  file="$(skill_dir "$name")/SKILL.md"
  while IFS= read -r pack; do
    [ -n "$pack" ] || continue
    pack_count=$((pack_count + 1))
    grep -q "](references/frameworks/$pack)" "$file" ||
      fail "framework pack is not linked from $(display_path "$file"): $pack"
  done < <(find "$pack_dir" -maxdepth 1 -type f -name '*.md' -exec basename {} \; | sort)
  grep -q '](references/frameworks/' "$file" ||
    fail "SKILL.md links no framework pack: $(display_path "$file")"
done
[ "$pack_count" -gt 0 ] || fail "no framework packs found under any skill"
pass "framework packs and their SKILL.md links stay in sync ($pack_count packs)"

# 8. SKILL.md stays within the progressive-disclosure size budget.
# Budgets are documented in references/skill-authoring.md.
SKILL_LINE_BUDGET=150
REFERENCE_LINE_BUDGET=200
DESCRIPTION_CHAR_BUDGET=400

for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  lines="$(wc -l < "$file" | tr -d '[:space:]')"
  [ "$lines" -le "$SKILL_LINE_BUDGET" ] ||
    fail "SKILL.md exceeds $SKILL_LINE_BUDGET lines ($lines): $(display_path "$file")"
done
pass "every SKILL.md is within the $SKILL_LINE_BUDGET-line budget"

# 9. Reference files stay small enough to load one at a time.
for name in "${skill_dirs[@]}"; do
  ref_dir="$(skill_dir "$name")/references"
  [ -d "$ref_dir" ] || continue
  while IFS= read -r ref; do
    lines="$(wc -l < "$ref" | tr -d '[:space:]')"
    [ "$lines" -le "$REFERENCE_LINE_BUDGET" ] ||
      fail "reference exceeds $REFERENCE_LINE_BUDGET lines ($lines): $(display_path "$ref")"
  done < <(find "$ref_dir" -type f -name '*.md' | sort)
done
pass "every reference file is within the $REFERENCE_LINE_BUDGET-line budget"

# 10. Descriptions stay cheap: one line, under budget, and they say when to use the skill.
for name in "${skill_dirs[@]}"; do
  file="$(skill_dir "$name")/SKILL.md"
  desc_lines="$(grep -c '^description:' "$file")"
  [ "$desc_lines" -eq 1 ] ||
    fail "expected exactly one 'description:' line, found $desc_lines: $(display_path "$file")"
  # A continued (multi-line) description would leave a non-key line before the closing '---'.
  awk 'NR>1 && /^---$/ {exit} /^description:/{found=1; next} found && !/^[a-z_]+:/ {exit 1}' "$file" ||
    fail "description spans multiple lines: $(display_path "$file")"
  desc="$(sed -n 's/^description:[[:space:]]*//p' "$file" | head -n 1)"
  chars="$(printf '%s' "$desc" | wc -m | tr -d '[:space:]')"
  [ "$chars" -le "$DESCRIPTION_CHAR_BUDGET" ] ||
    fail "description exceeds $DESCRIPTION_CHAR_BUDGET characters ($chars): $(display_path "$file")"
  case "$desc" in
    *"Use when"*|*"Use to"*|*"Use for"*|*"Use at"*|*"Use whenever"*) ;;
    *) fail "description never says when to use the skill: $(display_path "$file")" ;;
  esac
done
pass "every description is one line, within $DESCRIPTION_CHAR_BUDGET characters, and states when to use the skill"

# 11. Progressive disclosure: every reference file is reachable from its SKILL.md.
for name in "${skill_dirs[@]}"; do
  ref_dir="$(skill_dir "$name")/references"
  [ -d "$ref_dir" ] || continue
  file="$(skill_dir "$name")/SKILL.md"
  while IFS= read -r ref; do
    rel="references/${ref#"$ref_dir"/}"
    grep -q "]($rel)" "$file" ||
      fail "reference file is not linked from $(display_path "$file"): $rel"
  done < <(find "$ref_dir" -type f -name '*.md' | sort)
  grep -q '^## Reference Map$' "$file" ||
    fail "SKILL.md has reference files but no '## Reference Map' section: $(display_path "$file")"
done
pass "every reference file is linked from its skill's Reference Map"

# 12. Reference files must not dangle: relative links between them have to resolve.
for name in "${skill_dirs[@]}"; do
  ref_dir="$(skill_dir "$name")/references"
  [ -d "$ref_dir" ] || continue
  while IFS= read -r ref; do
    while IFS= read -r link; do
      [ -n "$link" ] || continue
      target="${link%%#*}"
      [ -f "$(dirname "$ref")/$target" ] ||
        fail "reference links a missing file: $(display_path "$ref") -> $link"
    done < <(grep -oE '\]\([a-z0-9][a-z0-9./-]*\.md' "$ref" | sed -E 's/^\]\(//')
  done < <(find "$ref_dir" -type f -name '*.md' | sort)
done
pass "every relative link between reference files resolves"

echo "All skill reference checks passed."
