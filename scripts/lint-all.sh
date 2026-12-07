#!/usr/bin/env bash
# Per-file lint pass. qmllint is the engine of qmlls (the Qt QML language
# server), so a clean qmllint with the project import paths is a clean LSP
# diagnostic set for that file.
set -uo pipefail
cd "$(dirname "$0")/.."

QML=/usr/lib/qt6/bin/qmllint
ALLOWED='unqualified|import|unused-imports|id-shadows-member|property-override|unresolved-type'
fail=0

echo "== QML / JS (qmllint, -I tools/kwin-stub) =="
for f in package/contents/ui/*.qml package/contents/ui/*.js; do
  out="$($QML -I tools/kwin-stub "$f" 2>&1)"
  errs=$(printf '%s\n' "$out" | grep -c 'Error:' || true)
  bad=$(printf '%s\n' "$out" | grep 'Warning:' | sed -n 's/.*: \([a-z-]*\): .*/\1/p' | grep -Ev "^($ALLOWED)$" | sort -u | tr '\n' ' ')
  warns=$(printf '%s\n' "$out" | grep -c 'Warning:' || true)
  if [ "$errs" != "0" ] || [ -n "$bad" ]; then
    printf 'FAIL  %-40s errors=%-2s warns=%-3s disallowed=%s\n' "$f" "$errs" "$warns" "${bad:-none}"
    fail=1
  else
    printf 'ok    %-40s errors=0  warns=%s\n' "$f" "$warns"
  fi
done

echo "== Python (ruff + py_compile) =="
for f in scripts/*.py; do
  st=ok
  ruff check "$f" >/tmp/opencode/ruff.out 2>&1 || st=FAIL
  python3 -m py_compile "$f" 2>/dev/null || st="$st+compile"
  [ "$st" = ok ] || fail=1
  printf '%-6s %s\n' "$st" "$f"
done

echo "== Shell (bash -n) =="
for f in scripts/*.sh; do
  if bash -n "$f" 2>/dev/null; then echo "ok     $f"; else
    echo "FAIL   $f"
    fail=1
  fi
done

echo "== XML / JSON / PO =="
for f in package/contents/config/main.xml package/contents/ui/config.ui; do
  xmllint --noout "$f" 2>/dev/null && echo "ok     $f" || {
    echo "FAIL   $f"
    fail=1
  }
done
for f in package/metadata.json; do
  python3 -m json.tool "$f" >/dev/null 2>&1 && echo "ok     $f" || {
    echo "FAIL   $f"
    fail=1
  }
done
for f in po/*.po; do
  msgfmt --check -o /dev/null "$f" 2>/dev/null && echo "ok     $f" || {
    echo "FAIL   $f"
    fail=1
  }
done

echo "== LSP project config =="
grep -q "importPaths=/usr/lib/qt6/qml" .qmlls.ini && echo "ok     .qmlls.ini" || {
  echo "FAIL   .qmlls.ini"
  fail=1
}
if [ -f tools/kwin-stub/org/kde/kwin/qmldir ] && [ -f tools/kwin-stub/org/kde/kwin/kwin-lint-stub.qmltypes ]; then
  echo "ok     kwin stub"
else
  echo "FAIL   kwin stub"
  fail=1
fi

[ "$fail" = 0 ] && echo "ALL FILES CLEAN" || echo "PROBLEMS FOUND"
