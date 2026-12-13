#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Reject Keys.on<Name>Pressed/Released handlers QML cannot have.

`Keys` is an attached object: it carries the generic onPressed/onReleased
signals plus ONE signal per named key, and nothing else. There is no
onJPressed/onHPressed, and the typo fails as the component instantiates, not
at lint time:

    Type ScreenView unavailable
    Cannot assign to non-existent property "onJPressed"

qmllint stays quiet (the attached object is outside its scope) and the test
suite never instantiates QML, so one letter handler takes the whole effect
down with the battery green. Letters and digits go through Keys.onPressed and
event.key.

Allowed names, the per-key signals Qt documents:
  Escape Return Enter Tab Backtab Delete Backspace Up Down Left Right Home End
  PageUp PageDown Menu Space

Usage: scripts/check-qml-keys.py [DIR]   (default package/)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import re
import sys

ALLOWED = frozenset(
    {
        "Backspace",
        "Backtab",
        "Delete",
        "Down",
        "End",
        "Enter",
        "Escape",
        "Home",
        "Left",
        "Menu",
        "PageDown",
        "PageUp",
        "Return",
        "Right",
        "Space",
        "Tab",
        "Up",
    }
)

# Empty <Name> is the generic Keys.onPressed/Keys.onReleased: legal.
HANDLER = re.compile(r"\bKeys\.on(\w*?)(Pressed|Released)\b")

ROOT = pathlib.Path(__file__).resolve().parent.parent


def scan_text(text):
    """Return (handlers found, findings) for one QML file's source."""
    handlers = 0
    findings = []
    for lineno, line in enumerate(text.splitlines(), 1):
        stripped = line.lstrip()
        if stripped.startswith(("//", "*")):
            continue  # a commented-out handler is not a handler
        for match in HANDLER.finditer(line):
            handlers += 1
            name = match.group(1)
            if name and name not in ALLOWED:
                findings.append((lineno, match.group(0)))
    return handlers, findings


def main(argv):
    root = pathlib.Path(argv[1]) if len(argv) > 1 else ROOT / "package"
    if not root.exists():
        print(f"check-qml-keys: no such path: {root}")
        return 2
    files = sorted(root.rglob("*.qml"))
    if not files:
        print(f"check-qml-keys: no .qml files under {root}")
        return 2
    total = 0
    bad = 0
    for path in files:
        try:
            text = path.read_text()
        except (OSError, UnicodeDecodeError) as err:
            print(f"check-qml-keys: {path}: {err}")
            return 2
        handlers, findings = scan_text(text)
        total += handlers
        for lineno, handler in findings:
            print(f"{path}:{lineno}: {handler} is not a Keys signal")
            bad += 1
    if bad:
        print(f"check-qml-keys: {bad} invalid handler(s) in {len(files)} file(s)")
        print("letters and digits go through Keys.onPressed and event.key")
        return 1
    print(f"OK ({total} handlers)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
