#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Hunt the QML/JS runtime errors qmllint cannot see.

The effect is pure QML + JS, so a function body that names a variable it never
declared fails ONLY at runtime: QML throws ReferenceError on the first call, the
rest of the function never runs, and the scene silently keeps its initial state
with the test suite green.

Two checks, both static, both on function bodies only:
  free   an identifier that is neither a parameter, nor a local declaration,
         nor an enclosing function's local, nor a QML file-scope name
         (property/id/signal/function), nor an import alias, nor a JS global.
  tdz    a const/let read before its own declaration in the same function
         (temporal dead zone): legal to parse, ReferenceError at runtime.

Usage: scripts/hunt-free-vars.py [DIR]   (default package/contents/ui)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import sys

# Avoid creating scripts/lib/__pycache__ (reuse lint scans the tree).
sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "lib"))

from free_vars_scan import scan_text, self_test


def main(argv):
    if "--self-test" in argv:
        return self_test()
    root = (
        pathlib.Path(argv[1]) if len(argv) > 1 else pathlib.Path("package/contents/ui")
    )
    if not root.exists():
        print(f"hunt-free-vars: no such path: {root}")
        return 2
    files = sorted(p for p in root.rglob("*") if p.suffix in (".qml", ".js"))
    findings = []
    for path in files:
        try:
            findings += scan_text(path.read_text(), str(path))
        except (OSError, UnicodeDecodeError) as err:
            print(f"hunt-free-vars: {path}: {err}")
            return 2
    for path, line, func, kind, name in findings:
        reason = (
            "never declared"
            if kind == "free"
            else "declared later in the same function"
        )
        print(f"{path}:{line}: {kind} in {func}(): {name} is used but {reason}")
    if findings:
        print(f"hunt-free-vars: {len(findings)} finding(s) in {len(files)} file(s)")
        return 1
    print(f"free vars: OK ({len(files)} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
