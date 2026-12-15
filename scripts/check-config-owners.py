#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep effect.configuration behind its single owner.

Raw kcfg reads (`effect.configuration.<Key>`) bypass every resolver: the value
reaches the paint as a string, a stale enum index or an undefined, and nothing
fails (the scene silently paints the wrong thing). One file owns the wiring
instead: ScreenCube.qml resolves every key once and the rest of the scene reads
the resulting properties.

Both .qml and .js files are scanned (generated modelBytes data excluded):
template-literal expressions `${effect.configuration.<Key>}` are code and
count, while plain template text and comments do not. The exceptions table
below is the allowlist, key by key. A file outside it that reads any key fails,
and an exception that starts reading a key it did not declare fails too:
growing the surface is an explicit edit of this table, not a side effect of a
patch.

Usage: scripts/check-config-owners.py [DIR]
       scripts/check-config-owners.py --self-test
       (default package/contents/ui)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_ROOT = ROOT / "package/contents/ui"

# The owner: may read any key.
OWNER = "ScreenCube.qml"

# file name -> the exact keys it may still read raw.
#   main.qml        the preset file name, resolved by UserPreset
#   ScreenView      live per-output bindings (opacities, camera, dim amount)
#   HullBackground  the 2D hull's own colours/gradient/fit, plus the dim key
EXCEPTIONS = {
    "main.qml": frozenset(
        {
            "EdgeAction",  # global screen edge action
            "EdgeSide",  # global screen edge side
            "GesturesOn",  # global gesture registration
            "MultiScreen",  # global multi-output draw/sync switch
            "Preset",  # reads the user preset layer for MultiScreen
            "PresetName",
        }
    ),
    "ScreenView.qml": frozenset(
        {
            "AutoRotate",
            "AutoRotateDelay",
            "AutoRotateSpeed",
            "BackgroundImageLayout",
            "BackgroundImageRotate",
            "BackgroundVideo",
            "CursorScreenOnly",
            "DimWhileRotating",
            "DimWhileRotatingAmount",
            "FaceFadeMs",
            "FaceOpacity",
            "FaceRotationOpacity",
            "MouseInvertedX",
            "MouseInvertedY",
            "RotationTransparency",
            "WindowLayerRotationOpacity",
        }
    ),
    "HullBackground.qml": frozenset(
        {
            "BackgroundColor",
            "BackgroundColor2",
            "BackgroundGradientRotation",
            "BackgroundGradientStop",
            "BackgroundGradientType",
            "BackgroundImageFit",
            "DimWhileRotating",
            "DimWhileRotatingAmount",
        }
    ),
}

# Files the allowlist has to find under the scan root.
LISTED_FILES = (OWNER, *EXCEPTIONS)

QUOTES = "\"'`"
LINE_COMMENT = "//"
BLOCK_COMMENT = "/*"

READ = re.compile(r"\bconfiguration\.(\w+)")


def blank(ch):
    """Space that keeps a line break."""
    return "\n" if ch == "\n" else " "


def scan_line_comment(text, index, out):
    """Blank a // comment up to its line break; return the next index."""
    end = text.find("\n", index)
    if end < 0:
        out.append(" " * (len(text) - index))
        return len(text)
    out.append(" " * (end - index))
    out.append("\n")
    return end + 1


def scan_block_comment(text, index, out):
    """Blank a /* */ comment, keeping its line breaks; return the next index."""
    end = text.find("*/", index)
    stop = len(text) if end < 0 else end + 2
    out.append("".join(blank(ch) for ch in text[index:stop]))
    return stop


def scan_string(text, index, out):
    """Blank a quoted string literal's contents, keeping its line breaks."""
    quote = text[index]
    index += 1
    out.append(quote)
    while index < len(text):
        char = text[index]
        if char == "\\" and index + 1 < len(text):
            out.append(blank(char))
            out.append(blank(text[index + 1]))
            index += 2
            continue
        out.append(blank(char))
        index += 1
        if char == quote:
            break
    return index


def scan_template_expr(text, index, out):
    """Copy one ${...} expression through the scanner; return past its }."""
    depth = 1
    while index < len(text) and depth > 0:
        char = text[index]
        pair = text[index : index + 2]
        if pair == LINE_COMMENT:
            index = scan_line_comment(text, index, out)
        elif pair == BLOCK_COMMENT:
            index = scan_block_comment(text, index, out)
        elif char in "\"'":
            index = scan_string(text, index, out)
        elif char == "`":
            index = scan_template(text, index, out)
        elif char == "{":
            out.append(char)
            depth += 1
            index += 1
        elif char == "}":
            out.append(char)
            depth -= 1
            index += 1
        else:
            out.append(char)
            index += 1
    return index


def scan_template(text, index, out):
    """Blank a template literal's text but keep its ${...} expressions."""
    out.append("`")
    index += 1
    while index < len(text):
        char = text[index]
        if char == "\\" and index + 1 < len(text):
            out.append(blank(char))
            out.append(blank(text[index + 1]))
            index += 2
            continue
        if char == "`":
            out.append("`")
            index += 1
            return index
        if char == "$" and index + 1 < len(text) and text[index + 1] == "{":
            out.append("${")
            index = scan_template_expr(text, index + 2, out)
            continue
        out.append(blank(char))
        index += 1
    return index


def blank_comments(text):
    """Blank comments and string text, keeping line breaks and template code."""
    out = []
    index = 0
    while index < len(text):
        char = text[index]
        pair = text[index : index + 2]
        if pair == LINE_COMMENT:
            index = scan_line_comment(text, index, out)
        elif pair == BLOCK_COMMENT:
            index = scan_block_comment(text, index, out)
        elif char == "`":
            index = scan_template(text, index, out)
        elif char in QUOTES:
            index = scan_string(text, index, out)
        else:
            out.append(char)
            index += 1
    return "".join(out)


def scan_text(text):
    """Return [(line, key)] for every raw configuration read in one file."""
    found = []
    for lineno, line in enumerate(blank_comments(text).splitlines(), 1):
        for match in READ.finditer(line):
            found.append((lineno, match.group(1)))
    return found


def read_source(path):
    """File text; an IO failure answers RuntimeError with the path."""
    try:
        return path.read_text()
    except (OSError, UnicodeDecodeError) as err:
        raise RuntimeError(f"{path}: {err}") from err


def evaluate_file(path):
    """Return (reads, findings) for one file, with the allowlist applied."""
    hits = scan_text(read_source(path))
    if path.name == OWNER:
        return len(hits), []
    allowed = EXCEPTIONS.get(path.name, frozenset())
    return len(hits), [hit for hit in hits if hit[1] not in allowed]


def collect(files):
    """Return (reads, owners, findings) for every file; raises RuntimeError."""
    reads = 0
    owners = 0
    findings = []
    for path in files:
        count, found = evaluate_file(path)
        reads += count
        if count and path.name == OWNER:
            owners += 1
        findings.extend((path, lineno, key) for lineno, key in found)
    return reads, owners, findings


def is_generated(path):
    """Generated modelBytes data carries no effect.configuration reads."""
    return path.name == "modelBytes.js" or "modelBytes" in path.parts[:-1]


def collect_files(root):
    """All QML and JS files under root, minus generated modelBytes data."""
    return sorted(
        path
        for path in root.rglob("*")
        if path.is_file() and path.suffix in (".qml", ".js") and not is_generated(path)
    )


def allowlist_problem(files):
    """Return why the allowlist does not match the tree, or None."""
    by_name = {}
    for path in files:
        if path.name not in LISTED_FILES:
            continue
        if path.name in by_name:
            return (
                f"check-config-owners: duplicate file name: {path} and {by_name[path.name]}\n"
                "the allowlist keys on the file name: rename one of them"
            )
        by_name[path.name] = path
    missing = sorted(name for name in LISTED_FILES if name not in by_name)
    if missing:
        return (
            "check-config-owners: allowlist names a file that is not under the tree: "
            + ", ".join(missing)
        )
    return None


def self_test():
    """Prove .js reads and template expressions are caught before the tree."""
    cases = [
        ("effect.configuration.Shape", [("Shape", 1)]),
        ("const v = effect.configuration.Preset;", [("Preset", 1)]),
        ("const t = `${effect.configuration.Background}`;", [("Background", 1)]),
        ("const t = `effect.configuration.NotCode`;", []),
        ("// effect.configuration.Comment\n/* configuration.Block */", []),
        (
            (
                'const t = `x ${f("configuration.InString")} '
                "${effect.configuration.Real}`;"
            ),
            [("Real", 1)],
        ),
        ("const t = `${ {a: effect.configuration.InObj}.a }`;", [("InObj", 1)]),
        (
            "const a = 1;\nconst t = `\n${effect.configuration.Line}\n`;",
            [("Line", 3)],
        ),
    ]
    for source, expected in cases:
        found = [(key, line) for line, key in scan_text(source)]
        if found != expected:
            print(
                f"check-config-owners: self-test expected {expected}, got {found} "
                f"for {source!r}"
            )
            return 1
    for path, want in (
        (pathlib.Path("modelBytes.js"), True),
        (pathlib.Path("modelBytes/chunk.js"), True),
        (pathlib.Path("domain/swim/helpers.js"), False),
    ):
        if is_generated(path) != want:
            print(f"check-config-owners: self-test generated filter failed for {path}")
            return 1
    print("check-config-owners: self-test OK")
    return 0


def shown_path(path):
    """Path relative to the repo when it lives inside it."""
    return path.relative_to(ROOT) if path.is_relative_to(ROOT) else path


def show_findings(findings):
    """Print one line per raw read outside the owner."""
    for path, lineno, key in findings:
        print(f"{shown_path(path)}:{lineno}: {key} is read outside its owner")


def main(argv):
    """Scan the tree; 0 clean, 1 findings, 2 setup problem."""
    if len(argv) > 1 and argv[1] == "--self-test":
        return self_test()
    root = pathlib.Path(argv[1]) if len(argv) > 1 else DEFAULT_ROOT
    if not root.exists():
        print(f"check-config-owners: no such path: {root}")
        return 2
    files = collect_files(root)
    if not files:
        print(f"check-config-owners: no .qml/.js files under {root}")
        return 2
    problem = allowlist_problem(files)
    if problem is not None:
        print(problem)
        return 2
    try:
        reads, owners, findings = collect(files)
    except RuntimeError as err:
        print(f"check-config-owners: {err}")
        return 2
    if not findings:
        print(f"OK ({reads} reads, {owners} owner)")
        return 0
    show_findings(findings)
    print(f"check-config-owners: {len(findings)} raw read(s) outside {OWNER}")
    print("resolve the key in ScreenCube.qml and pass a property down")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
