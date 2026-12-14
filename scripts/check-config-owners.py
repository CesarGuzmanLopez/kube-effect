#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep effect.configuration behind its single owner.

Raw kcfg reads (`effect.configuration.<Key>`) bypass every resolver: the value
reaches the paint as a string, a stale enum index or an undefined, and nothing
fails (the scene silently paints the wrong thing). One file owns the wiring
instead: ScreenCube.qml resolves every key once and the rest of the scene reads
the resulting properties.

The exceptions table below is the allowlist, key by key. A file outside it that
reads any key fails, and an exception that starts reading a key it did not
declare fails too: growing the surface is an explicit edit of this table, not a
side effect of a patch.

Usage: scripts/check-config-owners.py [DIR]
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
            "DistanceFactor",
            "FaceFadeMs",
            "FaceOpacity",
            "FaceRotationOpacity",
            "MouseInvertedX",
            "MouseInvertedY",
            "Preset",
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
    """Blank a string literal's contents, keeping its line breaks."""
    quote = text[index]
    index += 1
    out.append(quote)
    while index < len(text):
        char = text[index]
        if char == "\\" and index + 1 < len(text):
            out.append("  ")
            index += 2
            continue
        out.append(blank(char))
        index += 1
        if char == quote:
            break
    return index


def blank_comments(text):
    """Blank comments and string contents, keeping line breaks and quotes."""
    out = []
    index = 0
    while index < len(text):
        char = text[index]
        pair = text[index : index + 2]
        if pair == LINE_COMMENT:
            index = scan_line_comment(text, index, out)
        elif pair == BLOCK_COMMENT:
            index = scan_block_comment(text, index, out)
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


def allowlist_problem(files):
    """Return why the allowlist does not match the tree, or None."""
    by_name = {}
    for path in files:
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


def shown_path(path):
    """Path relative to the repo when it lives inside it."""
    return path.relative_to(ROOT) if path.is_relative_to(ROOT) else path


def show_findings(findings):
    """Print one line per raw read outside the owner."""
    for path, lineno, key in findings:
        print(f"{shown_path(path)}:{lineno}: {key} is read outside its owner")


def main(argv):
    """Scan the tree; 0 clean, 1 findings, 2 setup problem."""
    root = pathlib.Path(argv[1]) if len(argv) > 1 else DEFAULT_ROOT
    if not root.exists():
        print(f"check-config-owners: no such path: {root}")
        return 2
    files = sorted(root.rglob("*.qml"))
    if not files:
        print(f"check-config-owners: no .qml files under {root}")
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
