#!/usr/bin/env bash
# kube-effect — batería de verificación del paquete store-only.
# Uso: scripts/verify.sh [--fix] (--fix aplica qmlformat en vez de solo comprobar)
set -u
cd "$(dirname "$0")/.." || exit 1

QT6_BIN=${QT6_BIN:-/usr/lib/qt6/bin}
QML_IMPORT=${QML_IMPORT:-/usr/lib/qt6/qml}
# Reglas esperadas en cualquier efecto KWin en QML: contexto (effect,
# modelData, i18nd), tipos de KWin sin qmltypes propio y patrones de Loader.
ALLOWED='unqualified missing-property import unused-imports incompatible-type id-shadows-member property-override unresolved-type'

fail=0
note() { printf '%s\n' "$*"; }
bad() {
  note "FALLO: $*"
  fail=1
}

# 1. qmllint: sin categorías fuera de la lista admitida
files=$(find package -name '*.qml')
log=$(mktemp "${TMPDIR:-/tmp}/kube-qmllint.XXXXXX")
"$QT6_BIN/qmllint" -I "$QML_IMPORT" $files >"$log" 2>&1 || true
new=$(grep -oE '\[[a-z-]+\]$' "$log" | tr -d '[]' | sort -u | grep -vE "^($(echo "$ALLOWED" | tr ' ' '|'))$" || true)
if [ -n "$new" ]; then
  bad "qmllint: categorías nuevas: $new"
  grep -vE "\[($(echo "$ALLOWED" | tr ' ' '|'))\]" "$log" | head -20
else
  note "qmllint: OK (solo categorías admitidas)"
fi
rm -f "$log"

# 2. qmlformat: el árbol debe estar formateado (IndentWidth=2 via .qmlformat.ini)
if [ "${1:-}" = "--fix" ]; then
  "$QT6_BIN/qmlformat" -i $files
  note "qmlformat: aplicado"
else
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/kube-qmlfmt.XXXXXX")
  dirty=0
  for f in $files; do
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

# 7. el paquete no contiene nada que no sea QML/JS/config/metadata
extra=$(find package -type f ! -name '*.qml' ! -name '*.js' ! -name '*.xml' ! -name '*.ui' ! -name '*.json' | head)
if [ -n "$extra" ]; then bad "ficheros fuera del contrato store-only: $extra"; else note "paquete: solo QML/JS/config/metadata"; fi

exit "$fail"
