#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: CC0-1.0
"""Hunt the QML/JS runtime errors qmllint cannot see.

The effect is pure QML + JS, so a function body that names a variable it never
declared fails ONLY at runtime: QML throws ReferenceError on the first call,
the rest of the function never runs, and the scene silently keeps its initial
state (the 0.1 regression froze every fish at the origin this way, in both the
sprite and the .glb path, while the whole test suite stayed green).

Two checks, both static, both on function bodies only:
  free   an identifier that is neither a parameter, nor a local declaration,
         nor an enclosing function's local, nor a QML file-scope name
         (property/id/signal/function), nor an import alias, nor a JS global.
  tdz    a const/let read before its own declaration in the same function
         (temporal dead zone): legal to parse, ReferenceError at runtime.

Usage: scripts/hunt-free-vars.py [DIR]   (default package/contents/ui)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import re
import sys
import pathlib

KEYWORDS = set(
    """break case catch class const continue debugger default delete do else
export extends finally for function if import in instanceof let new return super switch
this throw try typeof var void while with yield of async await true false null""".split()
)

GLOBALS = set(
    """Math Number String Boolean Array Object JSON Date Map Set Symbol Promise
Infinity NaN undefined isNaN isFinite parseFloat parseInt Qt console print qsTr qsTrId
qsTranslate i18n i18nd i18ndc i18nc i18np encodeURI encodeURIComponent decodeURI
decodeURIComponent arguments eval globalThis Uint8Array Int8Array Uint16Array Int16Array
Uint32Array Int32Array Float32Array Float64Array ArrayBuffer DataView XMLHttpRequest
atob btoa setTimeout clearTimeout structuredClone effect""".split()
)

IDENT = r"[A-Za-z_$][\w$]*"


def strip(src):
    """Blank strings, comments and regex literals, keeping offsets and newlines."""
    out = list(src)
    i = 0
    n = len(src)

    def blank(a, b):
        for k in range(a, min(b, n)):
            if out[k] != "\n":
                out[k] = " "

    while i < n:
        c = src[i]
        if c in "\"'`":
            q = c
            blank(i, i + 1)
            i += 1
            while i < n:
                if src[i] == "\\":
                    blank(i, i + 2)
                    i += 2
                    continue
                blank(i, i + 1)
                i += 1
                if src[i - 1] == q:
                    break
            continue
        if src.startswith("//", i):
            j = src.find("\n", i)
            j = n if j < 0 else j
            blank(i, j)
            i = j
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            blank(i, j)
            i = j
            continue
        if c == "/":
            prev = src[:i].rstrip()[-1:]
            if prev in ("", "=", "(", ",", ":", "!", "&", "|", "?", "{", ";", "[", ">"):
                j = i + 1
                in_class = False
                while j < n:
                    ch = src[j]
                    if ch == "\\":
                        j += 2
                        continue
                    if ch == "[":
                        in_class = True
                    elif ch == "]":
                        in_class = False
                    elif ch == "/" and not in_class:
                        break
                    elif ch == "\n":
                        break
                    j += 1
                if j < n and src[j] == "/":
                    blank(i, j + 1)
                    i = j + 1
                    continue
        i += 1
    return "".join(out)


def brace_end(text, start):
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return i
    return len(text)


def params_of(raw):
    names = []
    for part in raw.split(","):
        head = re.split(r"[:=]", part)[0].strip()
        if re.fullmatch(IDENT, head):
            names.append(head)
    return names


def declarations(body):
    """(name, kind, offset) for every const/let/var in this body text."""
    found = []
    for m in re.finditer(r"\b(const|let|var)\s+([^;=\n]+)", body):
        for part in m.group(2).split(","):
            head = re.split(r"[:=]", part)[0]
            mm = re.match(r"\s*(" + IDENT + ")", head)
            if mm:
                found.append((mm.group(1), m.group(1), m.start()))
    return found


def locals_of(body):
    names = {n for n, _, _ in declarations(body)}
    for m in re.finditer(r"\bfunction\s+(" + IDENT + r")\s*\(([^)]*)\)", body):
        names.add(m.group(1))
        names.update(params_of(m.group(2)))
    for m in re.finditer(r"catch\s*\(\s*(" + IDENT + ")", body):
        names.add(m.group(1))
    for m in re.finditer(r"(" + IDENT + r")\s*=>", body):
        names.add(m.group(1))
    for m in re.finditer(r"\(\s*([^()]*)\)\s*=>", body):
        names.update(params_of(m.group(1)))
    return names


def file_scope(masked):
    """QML file-scope names: properties, ids, signals, imports, top-level consts."""
    names = set()
    for m in re.finditer(
        r"\bproperty\s+[A-Za-z_$][\w$.<>]*(?:\s*\[[^\]]*\])?\s+(" + IDENT + ")", masked
    ):
        names.add(m.group(1))
    for m in re.finditer(r"\bid\s*:\s*(" + IDENT + ")", masked):
        names.add(m.group(1))
    for m in re.finditer(r"\bsignal\s+(" + IDENT + ")", masked):
        names.add(m.group(1))
    for m in re.finditer(r"\b(?:const|let|var)\s+(" + IDENT + ")", masked):
        names.add(m.group(1))
    for m in re.finditer(r"^\s*(" + IDENT + r")\s*:", masked, re.M):
        names.add(m.group(1))
    for m in re.finditer(r'\bimport\s+"[^"]+"\s+as\s+(' + IDENT + ")", masked):
        names.add(m.group(1))
    for m in re.finditer(r"\bfunction\s+(" + IDENT + r")\s*\(", masked):
        names.add(m.group(1))
    return names


def scan_text(raw, label):
    text = strip(raw)
    funcs = []
    for m in re.finditer(r"\bfunction\s+(" + IDENT + r")\s*\(([^)]*)\)\s*\{", text):
        b = m.end() - 1
        funcs.append(
            {"name": m.group(1), "params": m.group(2), "b": b, "e": brace_end(text, b)}
        )
    masked = list(text)
    for f in funcs:
        for k in range(f["b"], min(f["e"] + 1, len(text))):
            if masked[k] != "\n":
                masked[k] = " "
    scope = file_scope("".join(masked))
    findings = []
    for f in funcs:
        body = text[f["b"] + 1 : f["e"]]
        params_all = set(params_of(f["params"]))
        local = set(params_all) | locals_of(body) | {f["name"]}
        for g in funcs:
            if g is not f and g["b"] < f["b"] and f["e"] < g["e"]:
                params_all |= set(params_of(g["params"]))
                local |= (
                    set(params_of(g["params"]))
                    | locals_of(text[g["b"] + 1 : g["e"]])
                    | {g["name"]}
                )
        seen_tdz = set()
        for m in re.finditer(r"(?<![\w$.])" + IDENT, body):
            name = m.group(0)
            if len(name) < 2 or name[0].isupper():
                continue
            if name in KEYWORDS or name in GLOBALS:
                continue
            if body[m.end() : m.end() + 1] == ":":
                continue
            line = raw[: f["b"] + 1 + m.start()].count("\n") + 1
            if name not in local and name not in scope:
                findings.append((label, line, f["name"], "free", name))
                continue
            if name in seen_tdz or name in params_all:
                continue
            own = [(kind, pos) for n, kind, pos in declarations(body) if n == name]
            if not own:
                continue
            first = min(pos for _, pos in own)
            if m.start() < first and {kind for kind, _ in own} <= {"const", "let"}:
                seen_tdz.add(name)
                findings.append((label, line, f["name"], "tdz", name))
    return findings


SELF_TEST = [
    ("clean", "function f(a) {\n  const b = a + 1;\n  return b;\n}\n", 0),
    ("free", "function f(a) {\n  return a + missing;\n}\n", 1),
    (
        "tdz",
        "function f(a) {\n  const x = fish.q;\n  const fish = 1;\n  return x + fish;\n}\n",
        1,
    ),
]


def self_test():
    bad = 0
    for name, src, want in SELF_TEST:
        got = len(scan_text(src, name))
        if got != want:
            bad += 1
            print("self-test %s: expected %d finding(s), got %d" % (name, want, got))
    if bad == 0:
        print("self-test: OK (clean, free and tdz fixtures)")
    return 0 if bad == 0 else 1


def main(argv):
    if "--self-test" in argv:
        return self_test()
    root = (
        pathlib.Path(argv[1]) if len(argv) > 1 else pathlib.Path("package/contents/ui")
    )
    if not root.exists():
        print("hunt-free-vars: no such path: %s" % root)
        return 2
    files = sorted(p for p in root.rglob("*") if p.suffix in (".qml", ".js"))
    findings = []
    for p in files:
        try:
            findings += scan_text(p.read_text(), str(p))
        except (OSError, UnicodeDecodeError) as err:
            print("hunt-free-vars: %s: %s" % (p, err))
            return 2
    for path, line, func, kind, name in findings:
        print(
            "%s:%d: %s in %s(): %s is used but %s"
            % (
                path,
                line,
                kind,
                func,
                name,
                "never declared"
                if kind == "free"
                else "declared later in the same function",
            )
        )
    if findings:
        print(
            "hunt-free-vars: %d finding(s) in %d file(s)" % (len(findings), len(files))
        )
        return 1
    print("free vars: OK (%d files)" % len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
