#!/usr/bin/env python3
"""Schema invariants for the Kube Effect (stdlib only, runs in CI).

The generic scripted KCM binds config.ui widgets to config/main.xml entries by
name, and a non-editable QComboBox to the *stored integer index* of an Enum.
kwinrc therefore keeps the enum index, so a reordered choice or a core.js
table out of sync silently changes what every user sees. The KCM also picks the
widget by the KConfigXT type: KConfigDialogManager writes the widget's user
property through the skeleton item, so a mismatched pair either drops the value
or silently truncates it (a QLineEdit for a Url, a QSpinBox for a Double, an
int widget for a Color). These checks catch exactly that drift, plus the layout
mistakes the KCM cannot report:

  * every Enum default is one of its choices, and choice names are unique;
  * core.js mirrors main.xml: same enum names, same order, indexes 0..n;
  * every entry has exactly one kcfg_* widget and vice versa;
  * each widget class matches the entry type (Url -> KUrlRequester,
    Color -> KColorButton, Int -> QSlider/QSpinBox, Double -> QDoubleSpinBox,
    Enum -> QComboBox, Bool -> QCheckBox, String -> QLineEdit);
  * no two form items share a (row, column) cell within one QFormLayout (the
    second one is dropped); the layout is walked recursively so widgets nested
    in tabs, scroll areas and group boxes are checked too;
  * Enum combos list the choices in schema order;
  * range widgets (QSlider, spin boxes) use the schema min/max when declared;
  * <connections> sender/receiver name existing widgets (QUiLoader drops a
    connection to a typo silently, and the generic KCM has no other logic) and
    the signal/slot pair agrees: toggled(bool) -> setEnabled/setVisible,
    valueChanged/currentIndexChanged(int) -> setValue/setCurrentIndex;
  * <entry> names are unique in main.xml (a duplicate silently collapses);
  * versionLabel matches "kube-effect " + metadata.json KPlugin.Version;
  * every enum combo driving a QStackedWidget has one page per choice, and
    page i mentions choice i (normalized text, the check_combo rule).

Requires Python 3.11+ (possessive regex quantifiers).

Run: python3 scripts/check-schema.py   (exit 1 with one line per problem)
"""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

# The possessive quantifiers in JS_FIELD need Python 3.11+; fail fast with a
# clear message instead of a cryptic re.error on older interpreters.
if sys.version_info < (3, 11):  # noqa: UP036 (guard for older interpreters)
    sys.exit("check-schema.py requires Python 3.11+ (possessive regex quantifiers)")

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "package/contents/config/main.xml"
UI = ROOT / "package/contents/ui/config.ui"
CONSTANTS = ROOT / "package/contents/ui/domain/common/constants/core.js"
# core.js is a facade: the enum tables and defaults live in the per-section
# modules, so both readers below must scan them or every check is skipped.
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
        "presets",
        "sources",
    )
)
# Atlantis kept its defaults in its own namespace so core.js stays small:
# read_scalar_constants must read BOTH or every DEFAULT_ATLANTIS_* is skipped
# in silence and the schema gate validates nothing of the aquarium.
ATLANTIS_CONSTANTS = ROOT / "package/contents/ui/domain/aquarium/atlantisConstants.js"
CHRISTMAS_CONSTANTS = (
    ROOT / "package/contents/ui/domain/christmas/christmasConstants.js"
)
# The WindowLayer* defaults live with their pure geometry helpers: read this
# file too or every layer default is skipped in silence.
LAYER_GEOMETRY = ROOT / "package/contents/ui/domain/common/geometry/layerGeometry.js"
METADATA = ROOT / "package/metadata.json"

KCFG = "{http://www.kde.org/standards/kcfg/1.0}"
JS_ENUM = re.compile(r"const\s+(\w+)\s*=\s*\{(.*?)\};", re.DOTALL)
JS_SCALAR = re.compile(
    r"const\s+(\w+)\s*=\s*(true|false|-?(?:\d+(?:\.\d*)?|\.\d+)|"
    r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'|\w+\.\w+)\s*;"
)
# Possessive quantifiers: the plain form backtracks polynomially on long
# whitespace/word runs (measured: 20k spaces ~3.9 s, 40k ~15 s). The classes
# are disjoint, so locking them off costs nothing in matches.
JS_FIELD = re.compile(r"(\w++)\s*+:\s++(-?\d++)")
SPIN_CLASSES = {"QSpinBox", "QDoubleSpinBox"}
RANGE_CLASSES = SPIN_CLASSES | {"QSlider"}
# KConfigXT type -> widget classes the generic KCM can bind to it.
# A <connection> only works when the slot takes the signal's argument type:
# an int signal into setEnabled(bool) is dropped at load, so the KCM looks
# alive but the gated widget never follows its switch.
SET_CURRENT_INDEX = "setCurrentIndex(int)"
SIGNAL_SLOTS = {
    "toggled(bool)": {"setEnabled(bool)", "setVisible(bool)"},
    "valueChanged(int)": {"setValue(int)", SET_CURRENT_INDEX},
    "currentIndexChanged(int)": {"setValue(int)", SET_CURRENT_INDEX},
}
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
# aliases cover the intentionally shorter names used by core.js and the
# window-layer geometry module (GAP_DEFAULT, SHADOW_DEFAULT, ...): without them
# those entries were silently skipped instead of validated.
DEFAULT_CONSTANT_ALIASES = {
    "BackgroundGradientStop": "DEFAULT_GRADIENT_STOP",
    "DimWhileRotatingAmount": "DEFAULT_DIM_AMOUNT",
    "FloorIOR": "FLOOR_IOR_DEFAULT",
    "WindowLayerGap": "GAP_DEFAULT",
    "WindowLayerLodFaces": "LOD_FACES_DEFAULT",
    "WindowLayerPlateOpacity": "PLATE_OPACITY_DEFAULT",
    "WindowLayerRotationOpacity": "ROTATION_OPACITY_DEFAULT",
    "WindowLayerShadow": "SHADOW_DEFAULT",
    "WindowLayerDeform": "DEFORM_DEFAULT",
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


def read_scalar_constants(constants):
    """Scalar constant name -> value, resolving enum-member references.

    Reads the core.js section modules, atlantisConstants.js,
    christmasConstants.js AND layerGeometry.js: the Atlantis, Christmas and
    WindowLayer* defaults live in those modules, and skipping one used to
    make the check pass without validating any of its entries."""
    values = {}
    for path in (
        CONSTANTS,
        *CONSTANT_MODULES,
        ATLANTIS_CONSTANTS,
        CHRISTMAS_CONSTANTS,
        LAYER_GEOMETRY,
    ):
        source = path.read_text(encoding="utf-8")
        for match in JS_SCALAR.finditer(source):
            name, raw = match.groups()
            value = _parse_scalar(raw, constants)
            if value is not None:
                values[name] = value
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
    scalar_constants = read_scalar_constants(constants)
    validated = 0
    for name, info in entries.items():
        if info["type"] == "Enum" or not info["has_default"]:
            continue
        constant_name = next(
            (
                candidate
                for candidate in default_constant_names(name)
                if candidate in scalar_constants
            ),
            None,
        )
        if constant_name is None:
            continue
        validated += 1
        actual = scalar_constants[constant_name]
        if not _same_default(info["default"], actual, info["type"]):
            problems.append(
                f"core.js {constant_name} for {name}: default {actual!r} "
                f"does not match main.xml {info['default']!r}"
            )
    return validated


def _read_widgets(root):
    widgets = {}
    duplicates = []
    for widget in root.iter("widget"):
        name = widget.get("name") or ""
        if not name.startswith("kcfg_"):
            continue
        entry = name[len("kcfg_") :]
        if entry in widgets:
            duplicates.append(entry)
        widgets[entry] = widget
    return widgets, duplicates


def _occupied_cells(item):
    """(row, column) cells one layout item occupies, honouring row/col spans."""
    row, column = item.get("row"), item.get("column")
    if row is None or column is None:
        return []
    rowspan = int(item.get("rowspan") or 1)
    colspan = int(item.get("colspan") or 1)
    return [
        (r, c)
        for r in range(int(row), int(row) + rowspan)
        for c in range(int(column), int(column) + colspan)
    ]


def _layout_cells(layout):
    occupied = []
    for item in layout.findall("item"):
        occupied.extend(_occupied_cells(item))
    return occupied


def read_connections(root):
    """(sender, signal, receiver, slot) for every designer <connection>."""
    connections = []
    for connection in root.iter("connection"):
        fields = [
            (connection.find(tag).text or "").strip()
            for tag in ("sender", "signal", "receiver", "slot")
        ]
        connections.append(tuple(fields))
    return connections


def _read_form_cells(root):
    # Cells are only unique inside one layout: every tab/section has its own
    # QFormLayout, so a (row, column) pair repeats across them by design.
    # colspan/rowspan occupy several cells: an item spanning (0,0)-(0,1)
    # clashes with a separate (0,1) item, which QFormLayout would drop.
    return [
        _layout_cells(layout)
        for layout in root.iter("layout")
        if layout.get("class") == "QFormLayout"
    ]


def read_ui():
    """(kcfg widgets, duplicated names, form cells, names, connections, root)."""
    root = ET.parse(UI).getroot()
    widgets, duplicates = _read_widgets(root)
    cells_by_layout = _read_form_cells(root)
    names = {widget.get("name") for widget in root.iter("widget") if widget.get("name")}
    connections = read_connections(root)
    return widgets, duplicates, cells_by_layout, names, connections, root


def norm(value):
    return "".join(ch for ch in value.lower() if ch.isalnum())


def combo_texts(widget):
    texts = []
    for item in widget.findall("item"):
        label = item.find("property[@name='text']/string")
        texts.append((label.text or "") if label is not None else "")
    return texts


def number_property(widget, name):
    for node in widget.findall(f"property[@name='{name}']/*"):
        if node.text is not None and node.text.strip():
            return float(node.text)
    return None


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


def check_widget_sets(entries, widgets, problems):
    missing_widget = sorted(set(entries) - set(widgets))
    orphan_widget = sorted(set(widgets) - set(entries))
    if missing_widget:
        problems.append(f"config.ui: entry without widget {missing_widget}")
    if orphan_widget:
        problems.append(f"config.ui: widget without entry {orphan_widget}")


def check_duplicate_cells(cells_by_layout, problems):
    for index, cells in enumerate(cells_by_layout, 1):
        duplicated = sorted({cell for cell in cells if cells.count(cell) > 1})
        if duplicated:
            problems.append(
                f"config.ui: duplicated form cells in form layout #{index} "
                f"(row, column) {duplicated}"
            )


def check_widget_class(name, widget, info, problems):
    allowed = WIDGET_CLASSES.get(info["type"])
    klass = widget.get("class")
    if allowed is None:
        problems.append(
            f"config.ui kcfg_{name}: no widget class known for KConfigXT type "
            f"{info['type']!r} (add it to WIDGET_CLASSES)"
        )
    elif klass not in allowed:
        expected = "/".join(sorted(allowed))
        problems.append(
            f"config.ui kcfg_{name}: {klass} cannot bind a {info['type']} entry "
            f"(expected {expected})"
        )


def check_combo(name, widget, info, problems):
    if widget.get("class") != "QComboBox" or not info["choices"]:
        return
    # An editable combo makes KConfigDialogManager save the text instead of the
    # index, silently corrupting the enum stored in kwinrc.
    editable = widget.find("property[@name='editable']/bool")
    if editable is not None and (editable.text or "").strip() == "true":
        problems.append(f"config.ui kcfg_{name}: enum combo must not be editable")
    texts = combo_texts(widget)
    if len(texts) != len(info["choices"]):
        problems.append(
            f"config.ui kcfg_{name}: {len(texts)} items, {len(info['choices'])} choices"
        )
    else:
        for choice, text in zip(info["choices"], texts):
            if norm(choice) not in norm(text):
                problems.append(
                    f"config.ui kcfg_{name}: item {text!r} does not match "
                    f"choice {choice!r} (order must follow main.xml)"
                )


def check_bounds(name, widget, info, problems):
    if widget.get("class") not in RANGE_CLASSES or not info["min"] or not info["max"]:
        return
    minimum = number_property(widget, "minimum")
    maximum = number_property(widget, "maximum")
    if minimum is None or maximum is None:
        problems.append(f"config.ui kcfg_{name}: range widget without bounds")
    elif abs(minimum - float(info["min"])) > 1e-6:
        problems.append(f"config.ui kcfg_{name}: minimum {minimum} != {info['min']}")
    elif abs(maximum - float(info["max"])) > 1e-6:
        problems.append(f"config.ui kcfg_{name}: maximum {maximum} != {info['max']}")


def check_connections(names, connections, problems):
    for sender, signal, receiver, slot in connections:
        if sender not in names:
            problems.append(f"config.ui connections: unknown sender {sender!r}")
        if receiver not in names:
            problems.append(f"config.ui connections: unknown receiver {receiver!r}")
        if not signal or not slot:
            problems.append(
                f"config.ui connections: {sender} -> {receiver} without a signal/slot pair"
            )
            continue
        allowed = SIGNAL_SLOTS.get(signal)
        if allowed is None:
            problems.append(
                f"config.ui connections: {sender} -> {receiver} uses unsupported "
                f"signal {signal!r} (add it to SIGNAL_SLOTS)"
            )
        elif slot not in allowed:
            problems.append(
                f"config.ui connections: {sender} -> {receiver}: {signal} needs "
                f"{'/'.join(sorted(allowed))}, not {slot!r}"
            )


def check_schema_duplicates(duplicates, problems):
    if duplicates:
        problems.append(f"main.xml: duplicated entry names {sorted(set(duplicates))}")


def check_version(root, problems):
    version = json.loads(METADATA.read_text(encoding="utf-8"))["KPlugin"]["Version"]
    label = root.find(".//widget[@name='versionLabel']/property[@name='text']/string")
    expected = f"kube-effect {version}"
    if label is None:
        problems.append("config.ui: versionLabel widget missing")
    elif (label.text or "").strip() != expected:
        problems.append(
            f"config.ui versionLabel: {(label.text or '').strip()!r} != {expected!r} "
            "(metadata.json KPlugin.Version)"
        )


def page_text(page):
    """Every visible string of one stacked page (labels, hints, tooltips)."""
    return " ".join((node.text or "") for node in page.iter("string"))


def check_stack_page_order(receiver, name, info, pages, problems):
    """One page per choice, and page i mentions choice i (the check_combo rule)."""
    if len(pages) != len(info["choices"]):
        problems.append(
            f"config.ui {receiver}: {len(pages)} pages, {name} has {len(info['choices'])} choices"
        )
    # A swapped pair of pages fails even with the right page count.
    for index, (choice, page) in enumerate(zip(info["choices"], pages)):
        if norm(choice) not in norm(page_text(page)):
            problems.append(
                f"config.ui {receiver}: page {index} ({page.get('name')}) does not "
                f"mention choice {choice!r} (pages must follow main.xml order)"
            )


def check_stack_pages(entries, root, connections, problems):
    by_name = {w.get("name"): w for w in root.iter("widget") if w.get("name")}
    for sender, signal, receiver, slot in connections:
        if signal != "currentIndexChanged(int)" or slot != "setCurrentIndex(int)":
            continue
        if not sender.startswith("kcfg_"):
            continue
        name = sender[len("kcfg_") :]
        info = entries.get(name)
        stack = by_name.get(receiver)
        if info is None or not info["choices"]:
            problems.append(
                f"config.ui connections: {sender} drives {receiver} without enum choices"
            )
            continue
        if stack is None:
            continue  # check_connections already reports the unknown receiver
        if stack.get("class") != "QStackedWidget":
            problems.append(
                f"config.ui connections: {receiver} receives setCurrentIndex(int) "
                f"but is a {stack.get('class')}"
            )
            continue
        check_stack_page_order(receiver, name, info, stack.findall("widget"), problems)


def check_ui(entries, widgets, duplicates, cells_by_layout, problems):
    check_widget_sets(entries, widgets, problems)
    if duplicates:
        problems.append(
            f"config.ui: duplicated kcfg_ widget names {sorted(set(duplicates))}"
        )
    check_duplicate_cells(cells_by_layout, problems)

    for name, widget in widgets.items():
        info = entries.get(name)
        if info is None:
            continue
        check_widget_class(name, widget, info, problems)
        check_combo(name, widget, info, problems)
        check_bounds(name, widget, info, problems)


def main():
    entries, schema_duplicates = read_schema()
    constants = read_constants()

    problems = []
    check_group_nesting(problems)
    check_schema_duplicates(schema_duplicates, problems)
    check_enums(entries, constants, problems)
    non_enum_defaults = check_non_enum_defaults(entries, constants, problems)

    if not UI.exists():
        # A virgin cube (e.g. the upstream KDE cube) ships no config.ui: it
        # relies on the generic scripted KCM, which auto-generates the form from
        # main.xml. There is no UI to cross-check then, so only the enum/schema
        # and core.js checks run.
        print(
            f"schema: {len(entries)} entries, {non_enum_defaults} non-enum defaults "
            "validated, no config.ui (generic KCM); UI checks skipped"
        )
        if problems:
            print("FAIL")
            for problem in problems:
                print(f" - {problem}")
            return 1
        print("OK: enum defaults/order, core.js (no config.ui)")
        return 0

    widgets, duplicates, cells_by_layout, names, connections, root = read_ui()
    cells = sum(len(occupied) for occupied in cells_by_layout)
    check_ui(entries, widgets, duplicates, cells_by_layout, problems)
    check_connections(names, connections, problems)
    check_version(root, problems)
    check_stack_pages(entries, root, connections, problems)

    enums = sum(1 for info in entries.values() if info["type"] == "Enum")
    print(
        f"schema: {len(entries)} entries ({enums} enums), "
        f"{len(widgets)} kcfg widgets, {cells} form cells, "
        f"{non_enum_defaults} non-enum defaults validated"
    )
    if problems:
        print("FAIL")
        for problem in problems:
            print(f" - {problem}")
        return 1
    print(
        "OK: enum defaults/order, core.js, widgets, form cells, connections, "
        "version label and stack page order"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
