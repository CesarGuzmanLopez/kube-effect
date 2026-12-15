# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""config.ui invariants for scripts/check-schema.py."""

import json
import xml.etree.ElementTree as ET

from schema_data import (
    METADATA,
    RANGE_CLASSES,
    SIGNAL_SLOTS,
    UI,
    WIDGET_CLASSES,
    norm,
)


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
    # Cells are only unique inside one layout: every tab has its own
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
