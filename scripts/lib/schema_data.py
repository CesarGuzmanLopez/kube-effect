# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Schema/core.js readers and invariants for scripts/check-schema.py."""

import re
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "package/contents/config/main.xml"
UI = ROOT / "package/contents/ui/config.ui"
CONSTANTS = ROOT / "package/contents/ui/domain/common/constants/core.js"
# core.js is a facade: the enum tables and defaults live in the per-section
# modules, so both readers below must scan them or their checks are skipped.
CONSTANT_MODULES = tuple(
    ROOT / f"package/contents/ui/domain/common/constants/{name}.js"
    for name in (
        "helpers",
        "background",
        "camera",
        "cylinder",
        "caps",
        "interior",
        "floor",
        "input",
        "presets",
        "sources",
        "transitions",
    )
)
# Defaults are spread over the real modules under domain/ (the core.js
# facade only re-exports `Mod.CONST` aliases): scanning the whole tree keeps
# layer/layerCoerce.js, atlantisConstants.js, christmasConstants.js and every
# future module in the check instead of silently skipping their entries.
DOMAIN = ROOT / "package/contents/ui/domain"
ATLANTIS_CONSTANTS = DOMAIN / "aquarium/atlantisConstants.js"
CHRISTMAS_CONSTANTS = DOMAIN / "christmas/christmasConstants.js"
# Kept as an exported name for callers: the facade lives here, while the
# defaults it re-exports live in layer/layerCoerce.js.
LAYER_GEOMETRY = DOMAIN / "common/geometry/layerGeometry.js"
METADATA = ROOT / "package/metadata.json"

KCFG = "{http://www.kde.org/standards/kcfg/1.0}"
JS_ENUM = re.compile(r"const\s+(\w+)\s*=\s*\{(.*?)\};", re.DOTALL)
JS_SCALAR = re.compile(
    r"const\s+(\w++)\s*=\s*(true|false|-?(?:\d+(?:\.\d*)?|\.\d+)|"
    r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'|\w++\.\w++)\s*;"
)
JS_IMPORT = re.compile(r'\.import\s+["\']([^"\']+)["\']\s+as\s+(\w++)')
JS_DECL = re.compile(r"\bconst\s+(\w++)\s*=")
# Possessive quantifiers: the plain form backtracks polynomially on long
# whitespace/word runs (20k spaces ~3.9 s). The classes are disjoint, so locking
# them off costs nothing in matches.
JS_FIELD = re.compile(r"(\w++)\s*+\s*:\s++(-?\d++)")
SPIN_CLASSES = {"QSpinBox", "QDoubleSpinBox"}
RANGE_CLASSES = SPIN_CLASSES | {"QSlider"}
# A <connection> only works when the slot takes the signal's argument type:
# an int signal into setEnabled(bool) is dropped at load, so the KCM looks
# alive but the gated widget never follows its switch.
SET_CURRENT_INDEX = "setCurrentIndex(int)"
SIGNAL_SLOTS = {
    "toggled(bool)": {"setEnabled(bool)", "setVisible(bool)"},
    "valueChanged(int)": {"setValue(int)", SET_CURRENT_INDEX},
    "currentIndexChanged(int)": {"setValue(int)", SET_CURRENT_INDEX},
}

# KConfigXT type -> widget classes the generic KCM can bind to it.
WIDGET_CLASSES = {
    "Bool": {"QCheckBox"},
    "Enum": {"QComboBox"},
    "Int": {"QSlider", "QSpinBox"},
    "Double": {"QDoubleSpinBox"},
    "String": {"QLineEdit"},
    "Url": {"KUrlRequester"},
    "Color": {"KColorButton"},
}

# Most value defaults use either DEFAULT_<ENTRY> or <ENTRY>_DEFAULT. These
# aliases cover the shorter names used by core.js and the window-layer geometry
# module (GAP_DEFAULT, PLATE_OPACITY_DEFAULT, ...): without them those entries
# are skipped instead of validated.
DEFAULT_CONSTANT_ALIASES = {
    "BackgroundGradientStop": "DEFAULT_GRADIENT_STOP",
    "DimWhileRotatingAmount": "DEFAULT_DIM_AMOUNT",
    "FloorIOR": "FLOOR_IOR_DEFAULT",
    "WindowLayerGap": "GAP_DEFAULT",
    "WindowLayerLodFaces": "LOD_FACES_DEFAULT",
    "WindowLayerPlateOpacity": "PLATE_OPACITY_DEFAULT",
    "WindowLayerRotationOpacity": "ROTATION_OPACITY_DEFAULT",
    "WindowLayerDeform": "DEFORM_DEFAULT",
    "WindowLayerEdgeColorOn": "EDGE_COLOR_ON_DEFAULT",
    "WindowLayerEdgeSolid": "EDGE_DEPTH_WRITE_DEFAULT",
}


def text_of(entry, tag):
    node = entry.find(f"{KCFG}{tag}")
    return (node.text or "").strip() if node is not None else ""


def read_schema():
    """(name -> type/choices/default/min/max in file order, duplicate names)."""
    entries = {}
    duplicates = []
    for entry in ET.parse(CONFIG).getroot().iter(f"{KCFG}entry"):
        name = entry.get("name")
        if name in entries:
            duplicates.append(name)
        entries[name] = {
            "type": entry.get("type"),
            "choices": [c.get("name") for c in entry.iter(f"{KCFG}choice")],
            "has_default": entry.find(f"{KCFG}default") is not None,
            "default": text_of(entry, "default"),
            "min": text_of(entry, "min"),
            "max": text_of(entry, "max"),
        }
    return entries, duplicates


def check_group_nesting(problems):
    """Every <entry> must sit inside a <group>.

    kconfig_compiler rejects a stray entry at the root of <kcfg>, and the
    generic KCM's KConfigLoader silently tolerates it, so an entry that drifts
    out of its group breaks the schema without breaking the KCM."""
    root = ET.parse(CONFIG).getroot()
    for entry in root.findall(f"{KCFG}entry"):
        problems.append(f"main.xml: entry '{entry.get('name')}' is outside any <group>")


def read_constants():
    """Enum name -> [(member, index)], from the const tables in core.js modules."""
    tables = {}
    for path in (CONSTANTS, *CONSTANT_MODULES):
        source = path.read_text(encoding="utf-8")
        for match in JS_ENUM.finditer(source):
            tables[match.group(1)] = [
                (k, int(v)) for k, v in JS_FIELD.findall(match.group(2))
            ]
    return tables


def _parse_scalar(raw, constants):
    """Parse one scalar constant, resolving enum-member references."""
    if raw in ("true", "false"):
        return raw == "true"
    if raw[0] in "\"'":
        return raw[1:-1]
    if re.fullmatch(r"-?(?:\d+(?:\.\d*)?|\.\d+)", raw):
        return float(raw) if "." in raw else int(raw)
    if "." in raw:
        enum_name, member = raw.split(".", 1)
        table = dict(constants.get(enum_name, []))
        return table.get(member)
    return None


_UNRESOLVED = object()


def _scalar_modules():
    """Every JS module under domain/, facade and real implementations alike."""
    return tuple(sorted(path.resolve() for path in DOMAIN.rglob("*.js")))


def _resolve_raw(path, raw, constants, imports, raws, seen, cache):
    """Resolve one scalar right-hand side, following module alias prefixes."""
    if raw in ("true", "false"):
        return raw == "true"
    if raw[0] in "\"'":
        return raw[1:-1]
    if re.fullmatch(r"-?(?:\d+(?:\.\d*)?|\.\d+)", raw):
        return float(raw) if "." in raw else int(raw)
    if "." in raw:
        prefix, member = raw.split(".", 1)
        if prefix in constants:
            table = dict(constants[prefix])
            return table.get(member, _UNRESOLVED)
        target = imports.get(path, {}).get(prefix)
        if target is not None:
            return _resolve_name(target, member, constants, imports, raws, seen, cache)
        return _UNRESOLVED
    return _UNRESOLVED


def _resolve_name(path, name, constants, imports, raws, seen, cache):
    """Resolve const <name> in <path>, memoized and cycle-safe."""
    key = (path, name)
    if key in cache:
        return cache[key]
    if key in seen:
        return _UNRESOLVED
    raw = raws.get(path, {}).get(name)
    if raw is None:
        return _UNRESOLVED
    seen.add(key)
    value = _resolve_raw(path, raw, constants, imports, raws, seen, cache)
    seen.discard(key)
    cache[key] = value
    return value


def _load_scalar_constants(constants):
    """(resolved values by name, declared sources by name)."""
    modules = _scalar_modules()
    imports = {}
    raws = {}
    declared = {}
    for path in modules:
        source = path.read_text(encoding="utf-8")
        aliases = {}
        for match in JS_IMPORT.finditer(source):
            aliases[match.group(2)] = (path.parent / match.group(1)).resolve()
        imports[path] = aliases
        raws[path] = {
            match.group(1): match.group(2) for match in JS_SCALAR.finditer(source)
        }
        for match in JS_DECL.finditer(source):
            declared.setdefault(match.group(1), []).append(path)
    cache = {}
    values = {}
    for path in modules:
        for name in raws[path]:
            value = _resolve_name(path, name, constants, imports, raws, set(), cache)
            if value is not _UNRESOLVED:
                values[name] = value
    return values, declared


def read_scalar_constants(constants):
    """Scalar constant name -> value, resolving enum and module references.

    Scans every module under domain/ and follows `.import ... as Alias`
    prefixes, so the WindowLayer* defaults in layer/layerCoerce.js (also
    re-exported by the layerGeometry.js facade), the Atlantis/Christmas
    defaults and every future module are validated instead of skipped."""
    values, _ = _load_scalar_constants(constants)
    return values


def default_constant_names(name):
    """Possible core.js names for a non-enum schema entry."""
    stem = re.sub(r"(?<!^)([A-Z])", r"_\1", name).upper()
    names = [DEFAULT_CONSTANT_ALIASES.get(name), f"DEFAULT_{stem}", f"{stem}_DEFAULT"]
    return [candidate for candidate in names if candidate]


def _same_default(expected, actual, entry_type):
    if entry_type == "Bool":
        return expected.lower() == ("true" if actual else "false")
    if entry_type in {"Int", "Double"}:
        try:
            return float(expected) == float(actual)
        except (TypeError, ValueError):
            return False
    if entry_type == "Color":
        return expected.casefold() == str(actual).casefold()
    return expected == str(actual)


def check_non_enum_defaults(entries, constants, problems):
    scalar_constants, declared_sources = _load_scalar_constants(constants)
    validated = 0
    for name, info in entries.items():
        if info["type"] == "Enum" or not info["has_default"]:
            continue
        candidates = default_constant_names(name)
        constant_name = next(
            (candidate for candidate in candidates if candidate in scalar_constants),
            None,
        )
        if constant_name is None:
            unresolved = [
                candidate for candidate in candidates if candidate in declared_sources
            ]
            for candidate in unresolved:
                paths = ", ".join(
                    str(path.relative_to(ROOT)) for path in declared_sources[candidate]
                )
                problems.append(
                    f"core.js {candidate} for {name}: declared in {paths} "
                    "but its value did not resolve"
                )
            continue
        validated += 1
        actual = scalar_constants[constant_name]
        if not _same_default(info["default"], actual, info["type"]):
            problems.append(
                f"core.js {constant_name} for {name}: default {actual!r} "
                f"does not match main.xml {info['default']!r}"
            )
    return validated


def norm(value):
    return "".join(ch for ch in value.lower() if ch.isalnum())


def check_enums(entries, constants, problems):
    for name, info in entries.items():
        if info["type"] != "Enum":
            continue
        choices = info["choices"]
        if len(set(choices)) != len(choices):
            problems.append(f"main.xml {name}: duplicate choice names {choices}")
        if info["default"] not in choices:
            problems.append(
                f"main.xml {name}: default {info['default']!r} is not one of {choices}"
            )
        table = constants.get(name)
        if table is None:
            problems.append(f"core.js: missing enum table {name}")
            continue
        members = [member for member, _ in table]
        values = [value for _, value in table]
        if members != choices:
            problems.append(
                f"core.js {name}: {members} does not match main.xml {choices}"
            )
        elif values != list(range(len(choices))):
            problems.append(
                f"core.js {name}: values {values} must be indexes 0..{len(choices) - 1}"
            )


def check_schema_duplicates(duplicates, problems):
    if duplicates:
        problems.append(f"main.xml: duplicated entry names {sorted(set(duplicates))}")
