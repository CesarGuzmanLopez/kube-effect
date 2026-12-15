# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Scope analysis and self-test fixtures for scripts/hunt-free-vars.py."""

import re

from free_vars_core import (
    FUNCTION,
    GLOBALS,
    IDENT,
    KEYWORDS,
    blank,
    brace_end,
    declarations,
    params_of,
    strip,
)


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
