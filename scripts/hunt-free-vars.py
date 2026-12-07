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

import pathlib
import re
import sys

KEYWORDS = {
    "break",
    "case",
    "catch",
    "class",
    "const",
    "continue",
    "debugger",
    "default",
    "delete",
    "do",
    "else",
    "export",
    "extends",
    "finally",
    "for",
    "function",
    "if",
    "import",
    "in",
    "instanceof",
    "let",
    "new",
    "return",
    "super",
    "switch",
    "this",
    "throw",
    "try",
    "typeof",
    "var",
    "void",
    "while",
    "with",
    "yield",
    "of",
    "async",
    "await",
    "true",
    "false",
    "null",
}


GLOBALS = {
    "Math",
    "Number",
    "String",
    "Boolean",
    "Array",
    "Object",
    "JSON",
    "Date",
    "Map",
    "Set",
    "Symbol",
    "Promise",
    "Infinity",
    "NaN",
    "undefined",
    "isNaN",
    "isFinite",
    "parseFloat",
    "parseInt",
    "Qt",
    "console",
    "print",
    "qsTr",
    "qsTrId",
    "qsTranslate",
    "i18n",
    "i18nd",
    "i18ndc",
    "i18nc",
    "i18np",
    "encodeURI",
    "encodeURIComponent",
    "decodeURI",
    "decodeURIComponent",
    "arguments",
    "eval",
    "globalThis",
    "Uint8Array",
    "Int8Array",
    "Uint16Array",
    "Int16Array",
    "Uint32Array",
    "Int32Array",
    "Float32Array",
    "Float64Array",
    "ArrayBuffer",
    "DataView",
    "XMLHttpRequest",
    "atob",
    "btoa",
    "setTimeout",
    "clearTimeout",
    "structuredClone",
    "effect",
}


IDENT = r"[A-Za-z_$][\w$]*"
FUNCTION = re.compile(r"\bfunction\s+(" + IDENT + r")\s*\(([^)]*)\)")
QUOTES = "\"'`"
REGEX_PREV = ("", "=", "(", ",", ":", "!", "&", "|", "?", "{", ";", "[", ">")


def blank(out, start, stop):
    """Blank a slice, keeping newlines so offsets and line numbers survive."""
    for k in range(start, min(stop, len(out))):
        if out[k] != "\n":
            out[k] = " "


def skip_string(src, i, out):
    """Blank one quoted literal, escapes included; answer the next index."""
    quote = src[i]
    blank(out, i, i + 1)
    i += 1
    while i < len(src):
        if src[i] == "\\":
            blank(out, i, i + 2)
            i += 2
            continue
        blank(out, i, i + 1)
        i += 1
        if src[i - 1] == quote:
            break
    return i


def skip_line_comment(src, i, out):
    stop = src.find("\n", i)
    stop = len(src) if stop < 0 else stop
    blank(out, i, stop)
    return stop


def skip_block_comment(src, i, out):
    stop = src.find("*/", i + 2)
    stop = len(src) if stop < 0 else stop + 2
    blank(out, i, stop)
    return stop


def regex_end(src, i):
    """Index just past a regex literal starting at i, or -1 for a division."""
    prev = src[:i].rstrip()[-1:]
    if prev not in REGEX_PREV:
        return -1
    j = i + 1
    in_class = False
    while j < len(src):
        ch = src[j]
        if ch == "\\":
            j += 2
            continue
        if ch == "[":
            in_class = True
        elif ch == "]":
            in_class = False
        elif ch == "/" and not in_class or ch == "\n":
            break
        j += 1
    return j + 1 if j < len(src) and src[j] == "/" else -1


def strip(src):
    """Blank strings, comments and regex literals; offsets stay intact."""
    out = list(src)
    i = 0
    while i < len(src):
        ch = src[i]
        if ch in QUOTES:
            i = skip_string(src, i, out)
        elif src.startswith("//", i):
            i = skip_line_comment(src, i, out)
        elif src.startswith("/*", i):
            i = skip_block_comment(src, i, out)
        elif ch == "/" and regex_end(src, i) > 0:
            stop = regex_end(src, i)
            blank(out, i, stop)
            i = stop
        else:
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
            mm = re.match(r"\s*(" + IDENT + ")", re.split(r"[:=]", part)[0])
            if mm:
                found.append((mm.group(1), m.group(1), m.start()))
    return found


def locals_of(body):
    names = {name for name, _, _ in declarations(body)}
    for m in re.finditer(r"catch\s*\(\s*(" + IDENT + ")", body):
        names.add(m.group(1))
    for m in FUNCTION.finditer(body):
        names.add(m.group(1))
        names.update(params_of(m.group(2)))
    for m in re.finditer(r"(" + IDENT + r")\s*=>", body):
        names.add(m.group(1))
    for m in re.finditer(r"\(\s*([^()]*)\)\s*=>", body):
        names.update(params_of(m.group(1)))
    return names


def file_scope(masked):
    """QML file-scope names: properties, ids, signals, imports, top-level names."""
    names = set()
    patterns = (
        r"\bproperty\s+[A-Za-z_$][\w$.<>]*(?:\s*\[[^\]]*\])?\s+(" + IDENT + ")",
        r"\bid\s*:\s*(" + IDENT + ")",
        r"\bsignal\s+(" + IDENT + ")",
        r"\b(?:const|let|var)\s+(" + IDENT + ")",
        r"^\s*(" + IDENT + r")\s*:",
        r'\bimport\s+"[^"]+"\s+as\s+(' + IDENT + ")",
    )
    for pattern in patterns:
        names.update(m.group(1) for m in re.finditer(pattern, masked, re.MULTILINE))
    names.update(m.group(1) for m in FUNCTION.finditer(masked))
    return names


def collect_functions(text):
    funcs = []
    for m in FUNCTION.finditer(text):
        open_brace = text.find("{", m.end())
        if open_brace < 0:
            continue
        funcs.append(
            {
                "name": m.group(1),
                "params": m.group(2),
                "b": open_brace,
                "e": brace_end(text, open_brace),
            }
        )
    return funcs


def mask_bodies(text, funcs):
    masked = list(text)
    for f in funcs:
        blank(masked, f["b"], f["e"] + 1)
    return "".join(masked)


def scope_for(text, f, funcs):
    """Locals of this function plus every enclosing one (nested closures)."""
    local = (
        set(params_of(f["params"])) | locals_of(text[f["b"] + 1 : f["e"]]) | {f["name"]}
    )
    for g in funcs:
        if g is not f and g["b"] < f["b"] and f["e"] < g["e"]:
            local |= set(params_of(g["params"])) | locals_of(text[g["b"] + 1 : g["e"]])
            local.add(g["name"])
    return local


def tdz_hit(name, body, offset, params):
    """True when this use reads a const/let declared later in the same body."""
    if name in params:
        return False
    own = [(kind, pos) for n, kind, pos in declarations(body) if n == name]
    if not own:
        return False
    kinds = {kind for kind, _ in own}
    return offset < min(pos for _, pos in own) and kinds <= {"const", "let"}


def check_identifier(name, body, offset, local, scope, params):
    """Answer 'free', 'tdz' or None for one identifier use."""
    if len(name) < 2 or name[0].isupper():
        return None
    if name in KEYWORDS or name in GLOBALS:
        return None
    if name not in local and name not in scope:
        return "free"
    return "tdz" if tdz_hit(name, body, offset, params) else None


def function_findings(f, text, funcs, scope, label, raw):
    body = text[f["b"] + 1 : f["e"]]
    local = scope_for(text, f, funcs)
    params = set(params_of(f["params"]))
    findings = []
    reported = set()
    for m in re.finditer(r"(?<![\w$.])" + IDENT, body):
        name = m.group(0)
        if body[m.end() : m.end() + 1] == ":":
            continue
        kind = check_identifier(name, body, m.start(), local, scope, params)
        if kind is None or (name in reported and kind == "tdz"):
            continue
        line = raw[: f["b"] + 1 + m.start()].count("\n") + 1
        findings.append((label, line, f["name"], kind, name))
        if kind == "tdz":
            reported.add(name)
    return findings


def scan_text(raw, label):
    text = strip(raw)
    funcs = collect_functions(text)
    scope = file_scope(mask_bodies(text, funcs))
    findings = []
    for f in funcs:
        findings += function_findings(f, text, funcs, scope, label, raw)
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
            print(f"self-test {name}: expected {want} finding(s), got {got}")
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
