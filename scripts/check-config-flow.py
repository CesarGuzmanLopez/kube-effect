#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep schema entries and Interior raw inputs in lockstep.

Two propagation contracts silently drift when a key is added only in one
place:
  * every main.xml entry is referenced from package/contents/ui (config.ui and
    generated modelBytes data do not count);
  * every raw input of Interior.qml (the *Raw kcfg props plus modelFile, image
    and spin) is aliased by Cube.qml, assigned by ScreenCube.qml and copied by
    FloorMirrorInterior.qml (an omitted mirror key breaks the reflection).

Usage: scripts/check-config-flow.py
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parent.parent
UI = ROOT / "package/contents/ui"
sys.path.insert(0, str(ROOT / "scripts/lib"))

from schema_data import read_schema

MAIN_XML = ROOT / "package/contents/config/main.xml"
INTERIOR = UI / "views/interior/Interior.qml"
CUBE = UI / "scene/cube/Cube.qml"
SCREEN_CUBE = UI / "scene/camera/ScreenCube.qml"
FLOOR_MIRROR_INTERIOR = UI / "scene/floor/FloorMirrorInterior.qml"

RAW_EXTRA = {"modelFile", "image", "spin"}
PROPERTY = re.compile(
    r"^\s*(?:required\s+)?(?:readonly\s+)?property\s+\S+\s+(\w+)\s*:",
    re.MULTILINE,
)
CUBE_ALIAS = re.compile(
    r"^\s*property\s+alias\s+(\w+)\s*:\s*interiorBlock\.(\w+)",
    re.MULTILINE,
)
ASSIGNMENT = re.compile(r"^\s*(\w+)\s*:", re.MULTILINE)
SCREEN_ASSIGNMENT = re.compile(r"^\s*(interior\w+)\s*:", re.MULTILINE)


def read_text(path):
    try:
        return path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as err:
        raise RuntimeError(f"{path}: {err}") from err


def ui_source_files():
    """QML/JS scene files minus config.ui and generated modelBytes data."""
    found = []
    for path in sorted(UI.rglob("*")):
        if not path.is_file() or path.suffix not in (".qml", ".js"):
            continue
        if path.name == "config.ui" or path.name == "modelBytes.js":
            continue
        if "modelBytes" in path.parts[:-1]:
            continue
        found.append(path)
    return found


def check_entries_referenced(entries, problems):
    text = "\n".join(read_text(path) for path in ui_source_files())
    missing = [
        name
        for name in entries
        if re.search(r"\b" + re.escape(name) + r"\b", text) is None
    ]
    if missing:
        problems.append(
            "main.xml entries not referenced under package/contents/ui: "
            + ", ".join(missing)
        )
    return len(entries) - len(missing)


def interior_raw_props(text):
    start = text.find("// === Inputs: RAW kcfg")
    end = text.find("// --- Resolved helpers", start)
    if start < 0 or end < 0:
        raise RuntimeError("Interior.qml: RAW inputs block not found")
    names = PROPERTY.findall(text[start:end])
    return [name for name in names if name.endswith("Raw") or name in RAW_EXTRA]


def cube_aliases(raw, problems):
    """raw prop -> Cube alias name, reporting missing/duplicate aliases."""
    raw_set = set(raw)
    aliases = {}
    for alias_name, target in CUBE_ALIAS.findall(read_text(CUBE)):
        if target not in raw_set:
            continue
        if target in aliases:
            problems.append(f"Cube.qml: Interior raw input '{target}' is aliased twice")
        aliases[target] = alias_name
    for prop in raw:
        if prop not in aliases:
            problems.append(f"Cube.qml: Interior raw input '{prop}' is not aliased")
    return aliases


def check_screen_cube(raw, aliases, problems):
    assigned = set(SCREEN_ASSIGNMENT.findall(read_text(SCREEN_CUBE)))
    for prop in raw:
        alias_name = aliases.get(prop)
        if alias_name is not None and alias_name not in assigned:
            problems.append(
                f"ScreenCube.qml: '{alias_name}' (Interior.{prop}) is not assigned"
            )


def check_mirror(raw, problems):
    copied = set(ASSIGNMENT.findall(read_text(FLOOR_MIRROR_INTERIOR)))
    for prop in raw:
        if prop not in copied:
            problems.append(
                f"FloorMirrorInterior.qml: Interior raw input '{prop}' is not copied"
            )


def check_interior_parity(problems):
    raw = interior_raw_props(read_text(INTERIOR))
    if not raw:
        problems.append("Interior.qml: no raw input properties found")
        return 0
    aliases = cube_aliases(raw, problems)
    check_screen_cube(raw, aliases, problems)
    check_mirror(raw, problems)
    return len(raw)


def main():
    try:
        entries, _ = read_schema()
        problems = []
        referenced = check_entries_referenced(entries, problems)
        raw_props = check_interior_parity(problems)
    except (RuntimeError, OSError, ET.ParseError) as err:
        print(f"check-config-flow: {err}")
        return 2
    if problems:
        for problem in problems:
            print(f"check-config-flow: {problem}")
        print(f"check-config-flow: {len(problems)} problem(s)")
        return 1
    print(
        "OK ("
        + f"{referenced} entries referenced, "
        + f"{raw_props} interior raw inputs propagated)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
