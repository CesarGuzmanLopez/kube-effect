#!/usr/bin/env bash
# kube-effect — batería de verificación del paquete store-only.
# Uso: scripts/verify.sh [--fix] (--fix aplica qmlformat en vez de solo comprobar)
set -u
cd "$(dirname "$0")/.." || exit 1

QT6_BIN=${QT6_BIN:-/usr/lib/qt6/bin}
QML_IMPORT=${QML_IMPORT:-/usr/lib/qt6/qml}
# Expected warning categories for any QML KWin effect: context lookups
# (effect, modelData, i18nd), KWin types without qmltypes and Loader patterns.
# missing-property/incompatible-type are NOT admitted: the runtime noise
# (dynamic delegates, Node-typed solid, KWin singletons, scalar->vector3d
# splat) is silenced with qmllint disable comments at the site or per file,
# so a NEW unknown-property assignment fails the battery.
ALLOWED='unqualified import unused-imports id-shadows-member property-override unresolved-type'

fail=0
note() { printf '%s\n' "$*"; }
bad() {
  note "FALLO: $*"
  fail=1
}

# 1. qmllint: any error (or non-zero exit) fails; warnings only in the
# admitted categories. NUL-delimited array: spaces-safe, and an empty find
# fails explicitly instead of letting qmllint read stdin.
mapfile -d '' files < <(find package -name '*.qml' -print0 | sort -z)
if [ "${#files[@]}" -eq 0 ]; then
  bad "qmllint: no .qml files under package/"
else
  log=$(mktemp "${TMPDIR:-/tmp}/kube-qmllint.XXXXXX")
  # -I tools/kwin-stub: typeinfo for org.kde.kwin (the upstream links that
  # module into kwin_wayland via ecm_add_qml_module QT_NO_PLUGIN: no qmldir on
  # disk). Lint-only stub; nothing here travels in package/.
  "$QT6_BIN/qmllint" -I "$QML_IMPORT" -I "$(pwd)/tools/kwin-stub" "${files[@]}" >"$log" 2>&1
  rc=$?
  if grep -q '^Error:' "$log"; then
    bad "qmllint: errors"
    grep '^Error:' "$log" | head -20
  elif [ "$rc" -ne 0 ]; then
    bad "qmllint: exit $rc"
    head -20 "$log"
  fi
  new=$(grep -oE '\[[a-z-]+\]$' "$log" | tr -d '[]' | sort -u | grep -vE "^($(echo "$ALLOWED" | tr ' ' '|'))$" || true)
  if [ -n "$new" ]; then
    bad "qmllint: categorías nuevas: $new"
    grep -vE "\[($(echo "$ALLOWED" | tr ' ' '|'))\]" "$log" | head -20
  elif [ "$rc" -eq 0 ]; then
    note "qmllint: OK (solo categorías admitidas)"
  fi
  rm -f "$log"
fi

# 2. qmlformat: el árbol debe estar formateado (IndentWidth=2 via .qmlformat.ini)
if [ "${1:-}" = "--fix" ]; then
  [ "${#files[@]}" -gt 0 ] && "$QT6_BIN/qmlformat" -i "${files[@]}"
  note "qmlformat: aplicado"
else
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/kube-qmlfmt.XXXXXX")
  dirty=0
  for f in "${files[@]}"; do
    "$QT6_BIN/qmlformat" "$f" >"$tmp/o" 2>/dev/null || {
      dirty=1
      continue
    }
    cmp -s "$tmp/o" "$f" || {
      note "qmlformat: sin formatear: $f"
      dirty=1
    }
  done
  rm -rf "$tmp"
  [ "$dirty" -eq 0 ] && note "qmlformat: OK" || bad "qmlformat: ejecuta scripts/verify.sh --fix"
fi

# 3. XML del KCM y esquema
xmllint --noout package/contents/ui/config.ui && note "xmllint config.ui: OK" || bad "xmllint config.ui"
xmllint --noout package/contents/config/main.xml && note "xmllint main.xml: OK" || bad "xmllint main.xml"

# 4. JSON del paquete
python3 -c "import json;json.load(open('package/metadata.json'))" && note "metadata.json: OK" || bad "metadata.json"

# 5. contrato KCM: main.xml <-> config.ui <-> constants.js
python3 scripts/check-schema.py || bad "check-schema"

# 6. el arnés debe seguir siendo bash válido
bash -n scripts/kwin-nested-test.sh && note "kwin-nested-test.sh: sintaxis OK" || bad "kwin-nested-test.sh"

# 7. el paquete no contiene nada que no sea QML/JS/config/metadata, salvo los
# catálogos compilados del KCM en contents/locale/<lang>/LC_MESSAGES/*.mo
extra=$(find package -type f ! -path 'package/contents/locale/*' ! -name '*.qml' ! -name '*.js' ! -name '*.xml' ! -name '*.ui' ! -name '*.json' | head)
stray=$(find package/contents/locale -type f ! -name '*.mo' 2>/dev/null | head)
if [ -n "$extra" ]; then
  bad "ficheros fuera del contrato store-only: $extra"
elif [ -n "$stray" ]; then
  bad "locale: ficheros que no son .mo: $stray"
else
  note "paquete: solo QML/JS/config/metadata (+locale .mo)"
fi

# 8. lógica pura: suite qmltestrunner (tests/, fuera del paquete)
tlog=$(mktemp "${TMPDIR:-/tmp}/kube-tests.XXXXXX")
if "$QT6_BIN/qmltestrunner" -input tests/ -import "$QML_IMPORT" >"$tlog" 2>&1; then
  note "tests: $(grep -oE '[0-9]+ passed' "$tlog" | tail -1)"
else
  bad "tests: qmltestrunner"
  tail -20 "$tlog"
fi
rm -f "$tlog"

# 9. i18n: los 6 locales del KCM existen y cada catálogo compila
i18n_ok=1
for lang in es fr zh_CN ja de pt_BR; do
  mo="package/contents/locale/$lang/LC_MESSAGES/kwin_effect_kube_effect.mo"
  [ -f "$mo" ] || {
    bad "i18n: falta $mo"
    i18n_ok=0
  }
  msgfmt --check -o /dev/null "po/$lang.po" 2>/dev/null || {
    bad "i18n: po/$lang.po no compila"
    i18n_ok=0
  }
done
[ "$i18n_ok" -eq 1 ] && note "i18n: 6 locales .mo presentes y po compilan (msgfmt --check)"

exit "$fail"
