#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep schema entries, Interior raw inputs and user presets in lockstep.

Three propagation contracts silently drift when a key is added only in one
place:
  * every main.xml entry is referenced from package/contents/ui (config.ui and
    generated modelBytes data do not count);
  * every raw input of Interior.qml (the *Raw kcfg props plus modelFile, image
    and spin) is aliased by Cube.qml, assigned by ScreenCube.qml and copied by
    FloorMirrorInterior.qml (an omitted mirror key breaks the reflection);
  * presets.js USER_PRESET_* lists, kube-preset-helper.py CORE_KEYS/OPTIONAL_KEYS
    and main.xml keys/types/defaults agree.

Usage: scripts/check-config-flow.py
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import ast
import math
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
PRESETS_JS = UI / "domain/common/constants/presets.js"
HELPER = ROOT / "scripts/lib/kube-preset-helper.py"
INTERIOR = UI / "views/interior/Interior.qml"
CUBE = UI / "scene/cube/Cube.qml"
SCREEN_CUBE = UI / "scene/camera/ScreenCube.qml"
FLOOR_MIRROR_INTERIOR = UI / "scene/floor/FloorMirrorInterior.qml"

RAW_EXTRA = {"modelFile", "image", "spin"}
PRESET_ARRAYS = (
    "USER_PRESET_KEYS",
    "USER_PRESET_REQUIRED_KEYS",
    "USER_PRESET_OPTIONAL_KEYS",
    "USER_PRESET_NUMBERS",
    "USER_PRESET_BOOLS",
    "USER_PRESET_OPTIONAL_NUMBERS",
    "USER_PRESET_OPTIONAL_BOOLS",
)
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
JS_ARRAY = re.compile(r"const\s+(\w+)\s*=\s*\[(.*?)\];", re.DOTALL)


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


def js_arrays(text):
    arrays = {}
    for name, body in JS_ARRAY.findall(text):
        if name in PRESET_ARRAYS:
            arrays[name] = re.findall(r'"([^"]*)"', body)
    if "USER_PRESET_REQUIRED_KEYS" not in arrays:
        alias = re.search(r"const\s+USER_PRESET_REQUIRED_KEYS\s*=\s*(\w+)\s*;", text)
        if alias is not None and alias.group(1) in arrays:
            arrays["USER_PRESET_REQUIRED_KEYS"] = arrays[alias.group(1)]
    return arrays


def helper_lists(text):
    tree = ast.parse(text)
    values = {}
    for node in tree.body:
        if not isinstance(node, ast.Assign) or len(node.targets) != 1:
            continue
        target = node.targets[0]
        if isinstance(target, ast.Name) and target.id in ("CORE_KEYS", "OPTIONAL_KEYS"):
            try:
                values[target.id] = ast.literal_eval(node.value)
            except (ValueError, SyntaxError):
                continue
    return values


def check_unique(label, values, problems):
    if len(set(values)) != len(values):
        problems.append(f"{label}: duplicate keys")


def compare_lists(label, left, right, problems):
    left_set, right_set = set(left), set(right)
    missing = sorted(left_set - right_set)
    extra = sorted(right_set - left_set)
    if missing:
        problems.append(f"{label}: missing {missing}")
    if extra:
        problems.append(f"{label}: unexpected {extra}")


def check_schema_default(key, info, problems):
    kind = info["type"]
    if not info["has_default"]:
        problems.append(f"main.xml {key}: preset key without default")
        return
    raw = info["default"]
    if kind == "Enum":
        if raw not in info["choices"]:
            problems.append(f"main.xml {key}: default {raw!r} is not a choice")
        return
    if kind == "Bool":
        if raw.lower() not in ("true", "false"):
            problems.append(f"main.xml {key}: Bool default {raw!r} is not true/false")
        return
    try:
        number = float(raw)
    except ValueError:
        problems.append(f"main.xml {key}: numeric default {raw!r} is invalid")
        return
    if not math.isfinite(number):
        problems.append(f"main.xml {key}: numeric default {raw!r} is not finite")
        return
    if info["min"] and number < float(info["min"]):
        problems.append(f"main.xml {key}: default {raw!r} below min {info['min']}")
    if info["max"] and number > float(info["max"]):
        problems.append(f"main.xml {key}: default {raw!r} above max {info['max']}")


def load_preset_data(problems):
    arrays = js_arrays(read_text(PRESETS_JS))
    helper = helper_lists(read_text(HELPER))
    missing_arrays = [name for name in PRESET_ARRAYS if name not in arrays]
    for name in missing_arrays:
        problems.append(f"presets.js: missing {name}")
    missing_helper = [
        name for name in ("CORE_KEYS", "OPTIONAL_KEYS") if name not in helper
    ]
    for name in missing_helper:
        problems.append(f"kube-preset-helper.py: missing {name}")
    if missing_arrays or missing_helper:
        return None, None
    return arrays, helper


def check_preset_lists(arrays, helper, problems):
    core = arrays["USER_PRESET_KEYS"]
    required = arrays["USER_PRESET_REQUIRED_KEYS"]
    optional = arrays["USER_PRESET_OPTIONAL_KEYS"]
    numbers = arrays["USER_PRESET_NUMBERS"]
    bools = arrays["USER_PRESET_BOOLS"]
    opt_numbers = arrays["USER_PRESET_OPTIONAL_NUMBERS"]
    opt_bools = arrays["USER_PRESET_OPTIONAL_BOOLS"]
    for name, values in (
        ("USER_PRESET_KEYS", core),
        ("USER_PRESET_OPTIONAL_KEYS", optional),
        ("USER_PRESET_NUMBERS", numbers),
        ("USER_PRESET_BOOLS", bools),
    ):
        check_unique(name, values, problems)
    if set(core) & set(optional):
        problems.append("presets.js: core and optional keys overlap")
    if required != core:
        problems.append(
            "presets.js: USER_PRESET_REQUIRED_KEYS does not match USER_PRESET_KEYS"
        )
    compare_lists(
        "presets.js vs kube-preset-helper.py core keys",
        core,
        helper["CORE_KEYS"],
        problems,
    )
    compare_lists(
        "presets.js vs kube-preset-helper.py optional keys",
        optional,
        helper["OPTIONAL_KEYS"],
        problems,
    )
    compare_lists(
        "USER_PRESET_OPTIONAL_NUMBERS",
        opt_numbers,
        [key for key in numbers if key in optional],
        problems,
    )
    compare_lists(
        "USER_PRESET_OPTIONAL_BOOLS",
        opt_bools,
        [key for key in bools if key in optional],
        problems,
    )
    return core, optional, numbers, bools


def check_preset_schema(entries, keys, numbers, bools, problems):
    schema_numbers = []
    schema_bools = []
    for key in keys:
        info = entries.get(key)
        if info is None:
            problems.append(f"main.xml: preset key '{key}' is not an entry")
            continue
        kind = info["type"]
        if kind == "Bool":
            schema_bools.append(key)
        elif kind in ("Enum", "Int", "Double"):
            schema_numbers.append(key)
        else:
            problems.append(f"main.xml {key}: preset key has unsupported type {kind}")
        if key in numbers and key in bools:
            problems.append(f"presets.js: '{key}' listed as number and bool")
        check_schema_default(key, info, problems)
    compare_lists("USER_PRESET_NUMBERS vs main.xml", numbers, schema_numbers, problems)
    compare_lists("USER_PRESET_BOOLS vs main.xml", bools, schema_bools, problems)
    return len(keys)


def check_presets(entries, problems):
    arrays, helper = load_preset_data(problems)
    if arrays is None:
        return 0
    core, optional, numbers, bools = check_preset_lists(arrays, helper, problems)
    return check_preset_schema(entries, core + optional, numbers, bools, problems)


def main():
    try:
        entries, _ = read_schema()
        problems = []
        referenced = check_entries_referenced(entries, problems)
        raw_props = check_interior_parity(problems)
        preset_keys = check_presets(entries, problems)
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
        + f"{raw_props} interior raw inputs propagated, "
        + f"{preset_keys} preset keys in parity)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
