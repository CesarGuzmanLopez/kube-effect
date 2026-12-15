#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Schema invariants for the Kube Effect (stdlib only, runs in CI).

The generic scripted KCM binds config.ui widgets to config/main.xml entries by
name, and a non-editable QComboBox to the *stored integer index* of an Enum.
kwinrc keeps that index, so a reordered choice or a core.js table out of sync
silently changes what every user sees. KConfigDialogManager writes the widget's
user property through the skeleton item, so a widget whose class does not match
the KConfigXT type drops the value or truncates it silently (a QLineEdit for a
Url, an int widget for a Color). The checks below catch that drift plus the
layout mistakes the KCM cannot report:

  * every Enum default is one of its choices, and choice names are unique;
  * core.js mirrors main.xml: same enum names, same order, indexes 0..n;
  * every entry has exactly one kcfg_* widget and vice versa;
  * each widget class matches the entry type (Url -> KUrlRequester,
    Color -> KColorButton, Int -> QSlider/QSpinBox, Double -> QDoubleSpinBox,
    Enum -> QComboBox, Bool -> QCheckBox, String -> QLineEdit);
  * no two form items share a (row, column) cell within one QFormLayout, tabs,
    scroll areas and group boxes included (the second one is dropped);
  * Enum combos list the choices in schema order;
  * range widgets (QSlider, spin boxes) use the schema min/max when declared;
  * <connections> name existing widgets (a typo'd connection is dropped
    silently) and the signal/slot pair agrees: toggled(bool) ->
    setEnabled/setVisible, valueChanged/currentIndexChanged(int) ->
    setValue/setCurrentIndex;
  * <entry> names are unique in main.xml;
  * versionLabel matches "kube-effect " + metadata.json KPlugin.Version;
  * every enum combo driving a QStackedWidget has one page per choice, and
    page i mentions choice i (normalized text).

Requires Python 3.11+ (possessive regex quantifiers).

Run: python3 scripts/check-schema.py   (exit 1 with one line per problem)
"""

import sys
from pathlib import Path

# Avoid creating scripts/lib/__pycache__ (reuse lint scans the tree).
sys.dont_write_bytecode = True

# JS_FIELD needs Python 3.11+ (possessive quantifiers): fail fast with a clear
# message instead of a cryptic re.error.
if sys.version_info < (3, 11):  # noqa: UP036 (guard for older interpreters)
    sys.exit("check-schema.py requires Python 3.11+ (possessive regex quantifiers)")

sys.path.insert(0, str(Path(__file__).resolve().parent / "lib"))

from schema_data import (
    UI,
    check_enums,
    check_group_nesting,
    check_non_enum_defaults,
    check_schema_duplicates,
    read_constants,
    read_schema,
)
from schema_ui import (
    check_connections,
    check_stack_pages,
    check_ui,
    check_version,
    read_ui,
)


def main():
    entries, schema_duplicates = read_schema()
    constants = read_constants()

    problems = []
    check_group_nesting(problems)
    check_schema_duplicates(schema_duplicates, problems)
    check_enums(entries, constants, problems)
    non_enum_defaults = check_non_enum_defaults(entries, constants, problems)

    if not UI.exists():
        # A virgin cube (e.g. the upstream KDE cube) ships no config.ui: the
        # generic scripted KCM generates the form from main.xml, so there is no
        # UI to cross-check and only the enum/schema and core.js checks run.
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
