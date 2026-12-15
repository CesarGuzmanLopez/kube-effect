#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Reject custom shaders that never write their output variable.

A Qt Quick 3D CustomMaterial vertex shader replaces the default vertex
pipeline, so it MUST assign POSITION; without it the mesh draws nothing at
all, silently (no warning, no error). Likewise the fragment stage must write
FRAGCOLOR. qmllint does not inspect GLSL and the test suite never compiles a
shader, so a missing assignment leaves the scene blank with the battery green.

Only assignments inside MAIN() count, and // or /* */ comments are ignored
(a commented-out assignment is not an assignment).

Every .vert/.frag under package/contents/ui is scanned (any shaders/
folder allowed by the store-only gate in verify.sh).

Usage: scripts/check-shaders.py [SCAN_DIR]
       scripts/check-shaders.py --self-test
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import re
import sys

OUTPUT = {
    ".vert": "POSITION",
    ".frag": "FRAGCOLOR",
}

MAIN = re.compile(r"\bMAIN\s*\(\s*\)\s*\{")
ASSIGN = {
    ".vert": re.compile(r"\bPOSITION\s*=(?!=)"),
    ".frag": re.compile(r"\bFRAGCOLOR\s*=(?!=)"),
}
COMMENT = re.compile(r"//[^\n]*|/\*.*?\*/", re.DOTALL)

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHADERS = ROOT / "package/contents/ui"


def strip_comments(text):
    """Blank out comments while preserving line breaks and offsets."""

    def repl(match):
        return re.sub(r"[^\n]", " ", match.group(0))

    return COMMENT.sub(repl, text)


def main_body(source, match):
    """Return the brace-balanced body of MAIN starting at match."""
    depth = 0
    start = match.end() - 1
    for idx in range(start, len(source)):
        ch = source[idx]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return source[start + 1 : idx]
    return source[start + 1 :]


def scan_text(path, text):
    """Return (main count, findings) for one shader file's source."""
    suffix = path.suffix
    output = OUTPUT[suffix]
    cleaned = strip_comments(text)
    mains = list(MAIN.finditer(cleaned))
    if not mains:
        return 0, [(1, f"no MAIN() in {path.suffix} shader")]
    findings = []
    for match in mains:
        body = main_body(cleaned, match)
        if not ASSIGN[suffix].search(body):
            lineno = cleaned.count("\n", 0, match.start()) + 1
            findings.append((lineno, f"MAIN() never assigns {output}"))
    return len(mains), findings


def self_test():
    """Prove the scanner's four contracts before trusting the tree."""
    cases = [
        (
            pathlib.Path("ok.vert"),
            "void MAIN() { POSITION = vec4(1.0); }",
            0,
        ),
        (
            pathlib.Path("ok.frag"),
            "void MAIN() { FRAGCOLOR = vec4(1.0); }",
            0,
        ),
        (
            pathlib.Path("missing.vert"),
            "void MAIN() { POSITION = vec4(0.0); }\nvoid OTHER() { POSITION = vec4(1.0); }",
            0,
        ),
        (
            pathlib.Path("missing.frag"),
            "void MAIN() { float x = 1.0; }",
            1,
        ),
        (
            pathlib.Path("commented.vert"),
            "void MAIN() { // POSITION = vec4(1.0);\n}",
            1,
        ),
        (
            pathlib.Path("block.frag"),
            "void MAIN() { /* FRAGCOLOR = vec4(1.0); */ }",
            1,
        ),
        (
            pathlib.Path("nomain.vert"),
            "float x = 1.0;",
            1,
        ),
    ]
    # missing.vert's first MAIN still writes POSITION, so it is clean; the
    # second MAIN is a separate entry point and the scanner checks all of them.
    cases[2] = (
        pathlib.Path("second.vert"),
        "void MAIN() { POSITION = vec4(0.0); }\nvoid MAIN() { float x = 0.0; }",
        1,
    )
    for path, text, want in cases:
        _, findings = scan_text(path, text)
        if len(findings) != want:
            print(
                f"check-shaders: self-test {path.name}: expected {want} finding(s), "
                f"got {len(findings)}"
            )
            return 1
    print("check-shaders: self-test OK")
    return 0


def main(argv):
    if len(argv) > 1 and argv[1] == "--self-test":
        return self_test()
    root = pathlib.Path(argv[1]) if len(argv) > 1 else SHADERS
    if not root.is_dir():
        print(f"check-shaders: no such directory: {root}")
        return 2
    files = sorted(p for p in root.rglob("*") if p.is_file() and p.suffix in OUTPUT)
    if not files:
        print(f"check-shaders: no .vert/.frag files under {root}")
        return 2
    total = 0
    bad = 0
    for path in files:
        try:
            text = path.read_text()
        except (OSError, UnicodeDecodeError) as err:
            print(f"check-shaders: {path}: {err}")
            return 2
        _, findings = scan_text(path, text)
        total += 1
        for lineno, message in findings:
            print(f"{path}:{lineno}: {message}")
            bad += 1
    if bad:
        print(f"check-shaders: {bad} finding(s) in {len(files)} shader(s)")
        print(
            "a CustomMaterial vertex shader must write POSITION; fragment must write FRAGCOLOR"
        )
        return 1
    print(f"OK ({total} shaders)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
