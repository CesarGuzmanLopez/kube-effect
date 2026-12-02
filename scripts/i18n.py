#!/usr/bin/env python3
"""Internationalization helpers for the Kube Effect (stdlib only).

The generic scripted KCM (kcm_kwin4_genericscripted) reads the metadata key
X-KWin-Config-TranslationDomain, registers package/contents/locale as the locale
directory of that domain and loads contents/ui/config.ui through QUiLoader with
a KLocalizedTranslator. That translator calls ki18nd(domain, sourceText) with no
context, so catalog entries use a plain msgid unless the .ui <string> carries a
comment/disambiguation attribute (then ki18ndc -> msgctxt). The source language
of config.ui is English; the QML runtime string uses i18nd with the same domain.

Subcommands:
  extract  regenerate po/messages.pot from config.ui <string> elements plus the
           i18nd/i18ndc calls in package/contents/ui/*.qml (msgctxt only when a
           comment is present). notr="true" strings are skipped.
  build    compile every po/<lang>.po with msgfmt --check into
           package/contents/locale/<lang>/LC_MESSAGES/<domain>.mo (dirs created).

Run: python3 scripts/i18n.py extract | build
"""

import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UI = ROOT / "package/contents/ui/config.ui"
QML_DIR = ROOT / "package/contents/ui"
PO_DIR = ROOT / "po"
POT = PO_DIR / "messages.pot"
LOCALE_DIR = ROOT / "package/contents/locale"
DOMAIN = "kwin_effect_kube_effect"
LANGS = ["es", "fr", "zh_CN", "ja", "de", "pt_BR"]

# i18nd("domain", "text") / i18ndc("domain", "context", "text") in QML.
QML_I18N = re.compile(
    r"\bi18ndc?\(\s*\"(?P<domain>[^\"]+)\"\s*,\s*"
    r"(?:\"(?P<ctx>[^\"]*)\"\s*,\s*)?\"(?P<text>[^\"]*)\"\s*\)"
)


def _escape(text):
    return (
        text.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\t", "\\t")
    )


def _po_string(prefix, text):
    """Render a gettext string literal, wrapping long lines like msgcat."""
    escaped = _escape(text)
    if len(escaped) + len(prefix) + 2 <= 78 and "\\n" not in escaped:
        return f'{prefix} "{escaped}"'
    # Split on the escaped newlines, keeping them at the end of each chunk.
    parts = escaped.split("\\n")
    lines = [f'{prefix} ""']
    for i, part in enumerate(parts):
        chunk = part + ("\\n" if i < len(parts) - 1 else "")
        if chunk:
            lines.append(f'"{chunk}"')
    return "\n".join(lines)


def _collect_ui(add):
    if UI.exists():
        for node in ET.parse(UI).getroot().iter("string"):
            if node.get("notr") == "true":
                continue
            add(node.get("comment"), node.text or "", "package/contents/ui/config.ui")


def _collect_qml(add):
    for qml in sorted(QML_DIR.glob("*.qml")):
        rel = str(qml.relative_to(ROOT))
        for match in QML_I18N.finditer(qml.read_text(encoding="utf-8")):
            if match.group("domain") != DOMAIN:
                continue
            add(match.group("ctx"), match.group("text"), rel)


def collect():
    """Ordered unique (msgctxt, msgid, source) from config.ui and QML i18nd."""
    entries = []
    seen = set()

    def add(ctx, text, source):
        if text is None or text == "":
            return
        key = (ctx, text)
        if key not in seen:
            seen.add(key)
            entries.append((ctx, text, source))

    _collect_ui(add)
    _collect_qml(add)
    return entries


def write_pot(entries):
    PO_DIR.mkdir(parents=True, exist_ok=True)
    out = [
        "# Kube Effect translation template.",
        "# Source language: English. Domain: " + DOMAIN + ".",
        "#, fuzzy",
        'msgid ""',
        'msgstr ""',
        '"Project-Id-Version: kube-effect\\n"',
        '"Report-Msgid-Bugs-To: \\n"',
        '"MIME-Version: 1.0\\n"',
        '"Content-Type: text/plain; charset=UTF-8\\n"',
        '"Content-Transfer-Encoding: 8bit\\n"',
        '"Plural-Forms: nplurals=2; plural=(n != 1);\\n"',
        "",
    ]
    for ctx, text, source in entries:
        out.append(f"#: {source}")
        if ctx:
            out.append(_po_string("msgctxt", ctx))
        out.append(_po_string("msgid", text))
        out.append('msgstr ""')
        out.append("")
    POT.write_text("\n".join(out), encoding="utf-8")
    return len(entries)


def extract():
    entries = collect()
    count = write_pot(entries)
    print(f"extract: {count} messages -> {POT.relative_to(ROOT)}")
    return 0


def build():
    if not shutil.which("msgfmt"):
        print("build: msgfmt not found (gettext-tools)", file=sys.stderr)
        return 1
    failures = 0
    for lang in LANGS:
        po = PO_DIR / f"{lang}.po"
        if not po.exists():
            print(f"build: missing {po.relative_to(ROOT)}", file=sys.stderr)
            failures += 1
            continue
        mo = LOCALE_DIR / lang / "LC_MESSAGES" / f"{DOMAIN}.mo"
        mo.parent.mkdir(parents=True, exist_ok=True)
        result = subprocess.run(
            ["msgfmt", "--check", "-o", str(mo), str(po)],
            check=False,
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            print(f"build: {lang} FAILED\n{result.stderr}", file=sys.stderr)
            failures += 1
        else:
            print(f"build: {lang} -> {mo.relative_to(ROOT)}")
    return 1 if failures else 0


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("extract", "build"):
        print("usage: scripts/i18n.py extract|build", file=sys.stderr)
        return 2
    return extract() if sys.argv[1] == "extract" else build()


if __name__ == "__main__":
    sys.exit(main())
