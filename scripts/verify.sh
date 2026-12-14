#!/usr/bin/env bash
# kube-effect - batería de verificación del paquete store-only.
# Uso: scripts/verify.sh [--fix] (--fix aplica qmlformat en vez de solo comprobar)
set -u
cd "$(dirname "$0")/.." || exit 1

QT6_BIN=${QT6_BIN:-/usr/lib/qt6/bin}
QML_IMPORT=${QML_IMPORT:-/usr/lib/qt6/qml}
# Expected warning categories for any QML KWin effect: KWin types without
# qmltypes, unused imports and Loader patterns. unqualified is NOT admitted:
# delegates run under "pragma ComponentBehavior: Bound" and qualify their outer
# ids, so a new implicit context lookup (the LSP's loudest diagnostic) fails the
# battery. missing-property/incompatible-type are NOT admitted either: that
# runtime noise (dynamic delegates, Node-typed solid, scalar->vector3d splat) is
# silenced with qmllint disable comments at the site.
ALLOWED='import unused-imports id-shadows-member property-override unresolved-type'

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
  # Only the CATEGORY line counts: a snippet echoed under the warning can end
  # with an index expression (litMats[palette]) and a bare ']' would report
  # "palette" as a new category.
  new=$(grep -E '^(Warning|Info): ' "$log" | grep -oE '\[[a-z-]+\]$' | tr -d '[]' | sort -u | grep -vE "^($(echo "$ALLOWED" | tr ' ' '|'))$" || true)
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
    # sha256sum (coreutils) instead of cmp: diffutils is not in the CI image.
    if [ "$(sha256sum "$tmp/o" | cut -d" " -f1)" != "$(sha256sum "$f" | cut -d" " -f1)" ]; then
      note "qmlformat: sin formatear: $f"
      dirty=1
    fi
  done
  rm -rf "$tmp"
  [ "$dirty" -eq 0 ] && note "qmlformat: OK" || bad "qmlformat: ejecuta scripts/verify.sh --fix"
fi

# 3. XML del KCM y esquema
xmllint --noout package/contents/ui/config.ui && note "xmllint config.ui: OK" || bad "xmllint config.ui"
xmllint --noout package/contents/config/main.xml && note "xmllint main.xml: OK" || bad "xmllint main.xml"

# 4. JSON del paquete
python3 -c "import json;json.load(open('package/metadata.json'))" && note "metadata.json: OK" || bad "metadata.json"

# 5. contrato KCM: main.xml <-> config.ui <-> core.js
python3 scripts/check-schema.py || bad "check-schema"

# 5b. cuerpos JS de QML y .js: un identificador libre o un const/let leído
# antes de su declaración solo falla en RUNTIME (ReferenceError): qmllint no
# modela el ámbito local de JS y la suite no ejecuta QML, así que la escena se
# queda en su estado inicial con todo en verde. El script prueba sus tres casos
# antes de mirar el árbol.
python3 scripts/hunt-free-vars.py --self-test || bad "hunt-free-vars (self-test)"
python3 scripts/hunt-free-vars.py || bad "hunt-free-vars"

# 5c. handlers Keys.on<Nombre>Pressed/Released: el objeto adjunto Keys solo
# tiene una señal por tecla documentada. onHPressed no existe y el componente
# no se instancia ("Type ScreenView unavailable"), con qmllint en verde; las
# letras van por Keys.onPressed y event.key.
python3 scripts/check-qml-keys.py || bad "check-qml-keys"

# 5d. dueño de effect.configuration: ScreenCube.qml resuelve las claves una vez
# y la escena lee propiedades. Un fichero nuevo que lea kcfg crudo (o un
# exceptuado que empiece a leer otra clave) falla aquí; la tabla de excepciones
# vive en el script, así que ampliarla es una decisión explícita.
python3 scripts/check-config-owners.py || bad "check-config-owners"

# 5e. shaders GLSL del agua: un CustomMaterial sustituye el pipeline vertex
# por defecto de Qt Quick 3D. Su vertex debe escribir POSITION (sin ello la
# malla no dibuja nada, en silencio) y su fragment FRAGCOLOR. Comentarios //
# o /* */ no cuentan como asignación.
python3 scripts/check-shaders.py || bad "check-shaders"

# 6. el arnés debe seguir siendo bash válido
bash -n scripts/kwin-nested-test.sh && note "kwin-nested-test.sh: sintaxis OK" || bad "kwin-nested-test.sh"
bash -n scripts/kube-preset.sh && note "kube-preset.sh: sintaxis OK" || bad "kube-preset.sh"
bash -n scripts/install.sh && note "install.sh: sintaxis OK" || bad "install.sh"

# 7. el paquete no contiene nada que no sea QML/JS/config/metadata, salvo los
# catálogos compilados del KCM en contents/locale/<lang>/LC_MESSAGES/*.mo, los
# assets binarios (jpg/png/exr) bajo contents/backgrounds/, los modelos de
# ejemplo (glb/gltf/obj/bin/mtl/png) bajo contents/examples/ y los shaders
# GLSL (.vert/.frag) del agua Atlantis bajo views/aquarium/shaders/.
extra=$(find package -type f ! -path 'package/contents/locale/*' ! -path 'package/contents/backgrounds/*.jpg' ! -path 'package/contents/backgrounds/*.png' ! -path 'package/contents/backgrounds/*.exr' ! -path 'package/contents/examples/*.glb' ! -path 'package/contents/examples/*.gltf' ! -path 'package/contents/examples/*.obj' ! -path 'package/contents/examples/*.bin' ! -path 'package/contents/examples/*.mtl' ! -path 'package/contents/examples/*.png' ! -path 'package/contents/ui/views/aquarium/shaders/*.vert' ! -path 'package/contents/ui/views/aquarium/shaders/*.frag' ! -name '*.qml' ! -name '*.js' ! -name '*.xml' ! -name '*.ui' ! -name '*.json' | head)
stray=$(find package/contents/locale -type f ! -name '*.mo' 2>/dev/null | head)
if [ -n "$extra" ]; then
  bad "ficheros fuera del contrato store-only: $extra"
elif [ -n "$stray" ]; then
  bad "locale: ficheros que no son .mo: $stray"
else
  note "paquete: solo QML/JS/config/metadata (+locale .mo, +backgrounds jpg/png/exr, +examples glb/gltf/obj/bin/mtl/png, +shaders aquarium vert/frag)"
fi

# 7b. los assets incluidos deben viajar: el panorama por defecto y cada ruta de
# EXAMPLE_PATHS (interior.js es la fuente única de la tabla).
test -s package/contents/backgrounds/default-360.exr || bad "backgrounds: falta o vacío package/contents/backgrounds/default-360.exr"
example_list=$(python3 -c '
import re
src = open("package/contents/ui/domain/common/constants/interior.js", encoding="utf-8").read()
m = re.search(r"const EXAMPLE_PATHS\s*=\s*\[(.*?)\];", src, re.S)
assert m, "EXAMPLE_PATHS missing from core.js"
for item in m.group(1).split(","):
    path = item.strip().strip(chr(34))
    if path:
        print(path)
') || bad "examples: no se pudo leer EXAMPLE_PATHS de core.js"
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  [ -f "package/contents/$rel" ] || bad "examples: falta package/contents/$rel (EXAMPLE_PATHS)"
done <<<"$example_list"

# 7c. los assets que la escena pinta también viajan: cada FISH_POOL[].path, la
# flora (GRASS_PATHS/ROCK_PATHS/CORAL_PATHS de atlantisFlora.js), las texturas
# de agua/suelo y cada ruta de CHRISTMAS_PROPS (christmasConstants.js es la
# fuente única de la tabla). Una ruta con typo deja el prop invisible en
# silencio.
asset_list=$(python3 -c '
import re
from pathlib import Path
ui = Path("package/contents/ui")
paths = []
for m in re.finditer(r"Qt\.resolvedUrl\(\"(?:\.\./)+(examples/[^\"]+)\"\)", (ui / "views/aquarium/AtlantisBubbles.qml").read_text(encoding="utf-8")):
    paths.append(m.group(1))
pool_src = (ui / "domain/aquarium/atlantisConstants.js").read_text(encoding="utf-8")
m = re.search(r"const FISH_POOL\s*=\s*\[(.*?)\];", pool_src, re.S)
assert m, "FISH_POOL missing from atlantisConstants.js"
for item in re.finditer(r"path:\s*\"([^\"]+)\"", m.group(1)):
    paths.append(item.group(1))
flora_src = (ui / "domain/aquarium/atlantisFlora.js").read_text(encoding="utf-8")
for key in ("GRASS_PATHS", "ROCK_PATHS", "CORAL_PATHS"):
    m = re.search(r"const " + key + r"\s*=\s*\[(.*?)\];", flora_src, re.S)
    assert m, f"{key} missing from atlantisFlora.js"
    for item in m.group(1).split(","):
        p = item.strip().strip(chr(34))
        if p:
            paths.append(p)
for m in re.finditer(r"Qt\.resolvedUrl\(\"(?:\.\./)+(backgrounds/[^\"]+)\"\)", (ui / "views/aquarium/AtlantisWater.qml").read_text(encoding="utf-8")):
    paths.append(m.group(1))
for m in re.finditer(r"Qt\.resolvedUrl\(\"(?:\.\./)+(backgrounds/[^\"]+)\"\)", (ui / "views/aquarium/AtlantisSeabed.qml").read_text(encoding="utf-8")):
    paths.append(m.group(1))
xmas_src = (ui / "domain/christmas/christmasConstants.js").read_text(encoding="utf-8")
m = re.search(r"const XMAS_DIR\s*=\s*" + chr(34) + r"([^" + chr(34) + r"]+)" + chr(34), xmas_src)
assert m, "XMAS_DIR missing from christmasConstants.js"
xmas_dir = m.group(1)
m = re.search(r"const CHRISTMAS_PROPS\s*=\s*\{(.*?)\};", xmas_src, re.S)
assert m, "CHRISTMAS_PROPS missing from christmasConstants.js"
props = m.group(1)
# Props style: XMAS_DIR + "file.glb" (directory prefix) or a plain relative
# path for the shared assets (groundTexture).
def prop_path(expr):
    name = re.search(chr(34) + "([^" + chr(34) + "]+)" + chr(34), expr).group(1)
    return xmas_dir + name if "XMAS_DIR" in expr else name
for key in ("centralTree", "groundTexture"):
    m = re.search(key + r":\s*([^,\n]+)", props)
    assert m, f"CHRISTMAS_PROPS.{key} missing from christmasConstants.js"
    paths.append(prop_path(m.group(1)))
for key in ("snowyPines", "gifts", "snowmen", "santas"):
    m = re.search(key + r":\s*\[(.*?)\]", props, re.S)
    assert m, f"CHRISTMAS_PROPS.{key} missing from christmasConstants.js"
    for item in m.group(1).split(","):
        if item.strip():
            paths.append(prop_path(item))
print("\n".join(paths))
') || bad "examples: no se pudieron leer las rutas de los assets"
# Una lista vacía pasaría el gate sin comparar nada: si una ruta deja de
# resolverse como '../...', el inventario se queda mudo y el gate miente.
[ -n "$asset_list" ] || bad "examples: la lista de assets salió VACÍA (¿cambió el formato de las rutas?)"
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  [ -f "package/contents/$rel" ] || bad "examples: falta package/contents/$rel (Atlantis/Christmas)"
done <<<"$asset_list"

# 8. lógica pura: suite qmltestrunner (tests/, fuera del paquete)
tlog=$(mktemp "${TMPDIR:-/tmp}/kube-tests.XXXXXX")
# offscreen: qmltestrunner needs a platform plugin and a CI container has no
# display (aborts without this).
if QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}" "$QT6_BIN/qmltestrunner" -input tests/ -import "$QML_IMPORT" >"$tlog" 2>&1; then
  note "tests: $(grep -oE '[0-9]+ passed' "$tlog" | tail -1)"
else
  bad "tests: qmltestrunner"
  tail -20 "$tlog"
fi
rm -f "$tlog"

# 9. i18n: los 6 locales del KCM existen, cada catálogo compila, está COMPLETO
# (0 fuzzy, 0 untranslated) y el .mo instalado es EXACTAMENTE el de ese po. Un
# po sin msgmerge tras cambiar un texto compila igual y reporta 0 untranslated,
# así que cada catálogo se compara contra un pot fresco (msgcmp). msgfmt
# --statistics no cuenta las obsoletas (#~).
i18n_ok=1
tmpot=$(mktemp "${TMPDIR:-/tmp}/kube-pot.XXXXXX")
have_pot=1
if ! python3 scripts/i18n.py extract --output "$tmpot" >/dev/null; then
  bad "i18n: extract falló"
  i18n_ok=0
  have_pot=0
fi
# gettext is optional on a slim image: name the missing tool once instead of a
# "msgmerge pendiente" verdict per locale.
have_msgcmp=1
if ! command -v msgcmp >/dev/null 2>&1; then
  bad "i18n: msgcmp no encontrado (gettext)"
  have_msgcmp=0
  i18n_ok=0
fi
for lang in es fr zh_CN ja de pt_BR; do
  mo="package/contents/locale/$lang/LC_MESSAGES/kwin_effect_kube_effect.mo"
  [ -s "$mo" ] || {
    bad "i18n: falta o vacío $mo"
    i18n_ok=0
  }
  # LC_ALL=C obligatorio: msgfmt --statistics localiza su salida ("traducción
  # difusa"/"mensaje sin traducir") y el parseo no casaría.
  tmpmo=$(mktemp "${TMPDIR:-/tmp}/kube-mo.XXXXXX")
  if ! stats=$(LC_ALL=C msgfmt --check --statistics -o "$tmpmo" "po/$lang.po" 2>&1); then
    bad "i18n: po/$lang.po no compila"
    i18n_ok=0
    rm -f "$tmpmo"
    continue
  fi
  fuzzy=$(printf '%s\n' "$stats" | grep -oE '[0-9]+ fuzzy' | grep -oE '[0-9]+' || true)
  untranslated=$(printf '%s\n' "$stats" | grep -oE '[0-9]+ untranslated' | grep -oE '[0-9]+' || true)
  if [ -n "$fuzzy" ] || [ -n "$untranslated" ]; then
    bad "i18n: po/$lang.po incompleto (${fuzzy:-0} fuzzy, ${untranslated:-0} untranslated)"
    i18n_ok=0
  fi
  if [ "$have_pot" -eq 1 ] && [ "$have_msgcmp" -eq 1 ] && ! msgcmp "po/$lang.po" "$tmpot" >/dev/null 2>&1; then
    bad "i18n: po/$lang.po no cubre los textos actuales (msgmerge pendiente)"
    i18n_ok=0
  fi
  if [ "$(sha256sum "$tmpmo" | cut -d" " -f1)" != "$(sha256sum "$mo" | cut -d" " -f1)" ]; then
    bad "i18n: $mo desactualizado (regenera: python3 scripts/i18n.py build)"
    i18n_ok=0
  fi
  rm -f "$tmpmo"
done
rm -f "$tmpot"
[ "$i18n_ok" -eq 1 ] && note "i18n: 6 locales .mo presentes y al día, po compilan y completos (0 fuzzy, 0 untranslated)"

# 9b. modelBytes.js: se GENERA de los .glb incluidos (solo canales de
# animación). Si el árbol cambia un modelo, este fichero queda viejo y los
# peces cargarían clips ausentes: se regenera y se compara.
before=$(sha256sum package/contents/ui/modelBytes.js | cut -d" " -f1)
if python3 scripts/gen-model-bytes.py >/dev/null 2>&1; then
  after=$(sha256sum package/contents/ui/modelBytes.js | cut -d" " -f1)
  if [ "$before" != "$after" ]; then
    bad "modelBytes.js estaba desactualizado y se regeneró: commitéalo"
  else
    note "modelBytes.js: al día ($(stat -c %s package/contents/ui/modelBytes.js) B)"
  fi
else
  bad "modelBytes.js: scripts/gen-model-bytes.py falló"
fi

# 9c. assimp: qt6-quick3d lo lista como dependencia OPCIONAL y sin él Qt
# rechaza TODO .glb (RuntimeLoader -> Unsupported). El efecto carga igual, solo
# se queda sin modelos, así que el aviso no falla la batería. La detección usa
# ldconfig (nombre de la LIBRERÍA): Arch la llama assimp, Debian/openSUSE
# libassimp5.
if ! ldconfig -p 2>/dev/null | grep -q 'libassimp'; then
  if command -v pacman >/dev/null 2>&1; then
    assimp_hint="sudo pacman -S assimp"
  elif command -v dnf >/dev/null 2>&1; then
    assimp_hint="sudo dnf install assimp"
  elif command -v apt >/dev/null 2>&1; then
    assimp_hint="sudo apt install libassimp5"
  elif command -v zypper >/dev/null 2>&1; then
    assimp_hint="sudo zypper install libassimp5"
  else
    assimp_hint="instala la librería assimp de tu distribución"
  fi
  note "aviso: falta assimp (dependencia opcional de qt6-quick3d): los .glb no cargarán. $assimp_hint"
fi

# 10. REUSE: cada fichero del repo lleva copyright y licencia SPDX (los assets
# binarios y los documentos sin cabecera se anotan en REUSE.toml). reuse lint
# falla si falta una anotación o si un texto de licencia queda sin usar.
if command -v reuse >/dev/null 2>&1; then
  reuse_cmd=(reuse)
elif command -v uvx >/dev/null 2>&1; then
  reuse_cmd=(uvx --quiet reuse)
else
  reuse_cmd=()
fi
if [ "${#reuse_cmd[@]}" -eq 0 ]; then
  bad "reuse: no instalado (Arch: pacman -S reuse · Fedora: dnf install reuse · Debian/Ubuntu: apt install reuse · openSUSE: zypper install reuse · o uvx reuse)"
elif reuse_out=$("${reuse_cmd[@]}" lint 2>&1); then
  note "reuse: $(printf '%s\n' "$reuse_out" | grep -oE '[0-9]+ / [0-9]+' | head -1) ficheros con copyright y licencia"
else
  bad "reuse lint"
  printf '%s\n' "$reuse_out" | tail -40
fi

exit "$fail"
