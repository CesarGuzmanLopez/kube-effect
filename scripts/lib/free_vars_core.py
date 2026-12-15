# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lexing/blanking primitives for scripts/hunt-free-vars.py."""

import re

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
QUOTES = "\"'\x60"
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
