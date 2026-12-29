#!/usr/bin/env python3
"""Check that the Make targets and paths named by the sphere-* skills exist in an official layout.

Usage: check_layout_facts.py [LAYOUTS_DIR]
LAYOUTS_DIR holds the layout checkouts and defaults to the parent of this repository. Without any
checkout there, the check is skipped. Exit: 0 all found or skipped, 1 something is missing.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LAYOUTS = ("sphere-layout", "sphere-orm-layout", "sphere-simple-layout", "sphere-telegram-layout")
CODE = re.compile(r"`([^`\n]+)`")
MAKE = re.compile(r"^make ([a-z][a-z0-9-]*(?:/[a-z0-9-]+)?)(?![\w/*-])")
PATH = re.compile(r"^(?:\.sphere|\.github|api|cmd|docs|internal|proto|scripts|swagger)/[\w./*{},-]*$")
# Named in the skills as something only some projects have.
OPTIONAL = {"internal/biz", "cmd/migrate", ".sphere/layout.lock.json"}
# Targets of the Makefile in the parent directory of the go-sphere repositories.
ORGANIZATION = {"layout-sync", "layout-drift"}


def expand(pattern):
    """Expand one {a,b} group and drop a trailing /**, so the rest can be globbed."""
    match = re.search(r"\{([^{}]*)\}", pattern)
    if match:
        return [p for part in match[1].split(",") for p in expand(pattern[:match.start()] + part + pattern[match.end():])]
    return [re.sub(r"(/\*\*)?/?$", "", pattern)]


def main():
    base = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent
    layouts = [base / name for name in LAYOUTS if (base / name / "Makefile").is_file()]
    if not layouts:
        print(f"[SKIP] no layout checkout in {base}; Make targets and paths were not checked")
        return 0
    targets, generated = set(ORGANIZATION), set()
    for layout in layouts:
        for makefile in [layout / "Makefile", *layout.glob("scripts/make/*.mk")]:
            targets |= set(re.findall(r"^([a-z][a-z0-9/_-]*):", makefile.read_text(encoding="utf-8"), re.M))
        ownership = json.loads((layout / ".sphere/layout.json").read_text(encoding="utf-8"))["ownership"]
        generated |= {expand(p)[0] for p in ownership["generated"]}

    def exists(path):
        if "xxx" in path or any(path == g or path.startswith(g + "/") for g in generated | OPTIONAL):
            return True
        return any(next(layout.glob(path), None) for layout in layouts)

    missing = []
    for file in sorted((ROOT / "skills/sphere").glob("*/**/*.md")):
        if "sphere-make" in file.parts or "sphere-crud" in file.parts:
            continue  # these also describe library repositories and frontend projects
        for number, line in enumerate(file.read_text(encoding="utf-8").splitlines(), 1):
            where = f"{file.relative_to(ROOT)}:{number}"
            for code in [line, *CODE.findall(line)]:
                command = MAKE.match(code)
                if command and command[1] not in targets:
                    missing.append(f"{where}: make {command[1]}")
                if PATH.match(code):
                    missing += [f"{where}: {p}" for p in expand(code) if p and not exists(p)]
    for item in missing:
        print(f"[FAIL] not in any layout: {item}")
    if not missing:
        print(f"[PASS] Make targets and paths in the sphere skills exist in {len(layouts)} layout(s)")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
