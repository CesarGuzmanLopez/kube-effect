# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Internal helper for scripts/kube-preset.sh (XML/JSON parsing only)."""

import json
import math
import sys
import xml.etree.ElementTree as ET

NS = "{http://www.kde.org/standards/kcfg/1.0}"
CORE_KEYS = [
    "Shape",
    "CubeFaceDisplacement",
    "DistanceFactor",
    "CapTop",
    "CapBottom",
    "Background",
    "InteriorSource",
    "Floor",
]
OPTIONAL_KEYS = [
    "Transition",
    "Fisheye",
    "BackgroundSpin",
    "DesktopLabels",
    "DesktopLabelPosition",
    "DesktopLabelSize",
    "DesktopLabelOpacity",
    "UnfoldOnOpen",
    "SnowOverlay",
    "SnowOverlayAmount",
    "ReflectHull",
    "WindowWobble",
    "WindowDragMove",
    "WallMode",
    "DragInertia",
    "WheelRotate",
    "MultiScreen",
]
ALL_KEYS = CORE_KEYS + OPTIONAL_KEYS
INT_TYPES = ("Enum", "Int")
READ_FAIL = "no se pudo leer "
MISSING_KEYS = ": faltan las claves "
MAIN_LABEL = "main.xml "


def fail(message):
    print("kube-preset: " + message, file=sys.stderr)
    raise SystemExit(1)


def parse_bound(config, key, node, tag):
    text = (node.findtext(NS + tag) or "").strip()
    if not text:
        return None
    try:
        value = float(text)
    except ValueError:
        fail(config + ": " + key + " tiene " + tag + " no numérico")
    if not math.isfinite(value):
        fail(config + ": " + key + " tiene " + tag + " no finito")
    return value


def read_entries(config):
    try:
        root = ET.parse(config).getroot()
    except OSError as error:
        fail(READ_FAIL + config + ": " + str(error))
    found = {}
    for node in root.iter(NS + "entry"):
        name = node.get("name")
        if name in ALL_KEYS and name not in found:
            found[name] = {
                "type": node.get("type"),
                "choices": [choice.get("name") for choice in node.iter(NS + "choice")],
                "default": (node.findtext(NS + "default") or "").strip(),
                "min": parse_bound(config, name, node, "min"),
                "max": parse_bound(config, name, node, "max"),
            }
    missing = [key for key in CORE_KEYS if key not in found]
    if missing:
        fail(config + MISSING_KEYS + ", ".join(missing))
    return found


def active_keys(entries):
    """Core keys first, then the optional keys present in this main.xml."""
    return CORE_KEYS + [key for key in OPTIONAL_KEYS if key in entries]


def in_range(info, value):
    return (info["min"] is None or value >= info["min"]) and (
        info["max"] is None or value <= info["max"]
    )


def default_value(info, key):
    kind = info["type"]
    if kind == "Enum":
        if info["default"] not in info["choices"]:
            fail(
                MAIN_LABEL
                + key
                + ": default '"
                + info["default"]
                + "' no es una opción"
            )
        return info["choices"].index(info["default"])
    if kind == "Bool":
        lowered = info["default"].lower()
        if lowered not in ("true", "false"):
            fail(MAIN_LABEL + key + ": default booleano inválido")
        return lowered == "true"
    try:
        number = float(info["default"])
    except ValueError:
        fail(MAIN_LABEL + key + ": default no numérico")
    if not math.isfinite(number):
        fail(MAIN_LABEL + key + ": default no finito")
    if kind == "Int":
        if not number.is_integer():
            fail(MAIN_LABEL + key + ": default entero inválido")
        value = int(number)
    else:
        value = number
    if not in_range(info, value):
        fail(MAIN_LABEL + key + ": default fuera de rango")
    return value


def default_text(info, key):
    value = default_value(info, key)
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def coerce_bool(text):
    lowered = text.lower()
    if lowered in ("true", "1"):
        return True
    if lowered in ("false", "0"):
        return False
    return None


def coerce_int(info, kind, number):
    if not number.is_integer():
        return None
    value = int(number)
    if kind == "Enum":
        choices = info["choices"]
        return value if choices and 0 <= value < len(choices) else None
    return value if in_range(info, value) else None


def coerce(info, raw):
    kind = info["type"]
    text = str(raw).strip()
    if kind == "Bool":
        return coerce_bool(text)
    try:
        number = float(text)
    except ValueError:
        return None
    if not math.isfinite(number):
        return None
    if kind in INT_TYPES:
        return coerce_int(info, kind, number)
    return number if in_range(info, number) else None


def mode_defaults(config):
    entries = read_entries(config)
    for key in active_keys(entries):
        info = entries[key]
        print(key + "\t" + info["type"] + "\t" + default_text(info, key))


def mode_write(config, path):
    entries = read_entries(config)
    values = {}
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            line = line.rstrip("\n")
            if "=" not in line:
                continue
            key, raw = line.split("=", 1)
            if key not in entries:
                continue
            value = coerce(entries[key], raw)
            if value is not None:
                values[key] = value
    # Every active key ships: an incomplete file would silently leave layer
    # holes. Core keys keep their order first, extended keys follow.
    keys = active_keys(entries)
    ordered = {key: values.get(key, default_value(entries[key], key)) for key in keys}
    try:
        payload = json.dumps(ordered, indent=2, ensure_ascii=False, allow_nan=False)
    except ValueError as error:
        fail("no se pudo serializar el JSON: " + str(error))
    sys.stdout.write(payload + "\n")


def reject_json_constant(name):
    raise ValueError("constante no finita " + name)


def load_preset(path):
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle, parse_constant=reject_json_constant)
    except OSError as error:
        fail(READ_FAIL + path + ": " + str(error))
    except ValueError as error:
        fail(path + ": JSON inválido (" + str(error) + ")")
    if not isinstance(data, dict):
        fail(path + ": el JSON debe ser un objeto")
    missing = [key for key in CORE_KEYS if key not in data]
    if missing:
        fail(path + MISSING_KEYS + ", ".join(missing))
    return data


def print_value(info, key, value):
    if info["type"] == "Bool":
        print(key + "\tbool\t" + ("true" if value else "false"))
    elif info["type"] in INT_TYPES:
        print(key + "\tint\t" + str(value))
    else:
        print(key + "\tdouble\t" + str(value))


def mode_validate(config, path):
    entries = read_entries(config)
    data = load_preset(path)
    for key in active_keys(entries):
        if key not in data:
            # Extended keys are an optional subset: a file with only the core
            # eight (or any subset of the extras) stays valid.
            if key in OPTIONAL_KEYS:
                continue
            fail(path + MISSING_KEYS + key)
        value = coerce(entries[key], data[key])
        if value is None:
            fail(path + ": valor inválido en " + key)
        print_value(entries[key], key, value)


def mode_factory(config):
    try:
        root = ET.parse(config).getroot()
    except OSError as error:
        fail(READ_FAIL + config + ": " + str(error))
    for node in root.iter(NS + "entry"):
        if node.get("name") == "Preset":
            for choice in node.iter(NS + "choice"):
                print(choice.get("name"))
            return
    fail(config + ": falta la entrada Preset")


def main(argv):
    if len(argv) < 3:
        fail("uso interno inválido")
    config, mode = argv[1], argv[2]
    if mode == "defaults":
        mode_defaults(config)
    elif mode == "write" and len(argv) == 4:
        mode_write(config, argv[3])
    elif mode == "validate" and len(argv) == 4:
        mode_validate(config, argv[3])
    elif mode == "factory":
        mode_factory(config)
    else:
        fail("uso interno inválido")


main(sys.argv)
