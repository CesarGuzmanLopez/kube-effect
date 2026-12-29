# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Steps 7-7c of scripts/verify.sh: store-only package and bundled assets.

verify_check_assets() {
  # 7. el paquete no contiene nada que no sea QML/JS/config/metadata, salvo los
  # catálogos compilados del KCM en contents/locale/<lang>/LC_MESSAGES/*.mo, los
  # assets binarios (jpg/png/exr) bajo contents/backgrounds/, los modelos del
  # KCM (glb/gltf/obj/bin/mtl/png) bajo contents/models/ y contents/assets/ y
  # GLSL (.vert/.frag) bajo cualquier carpeta shaders/ dentro de contents/ui/.
  extra=$(find package -type f ! -path 'package/contents/locale/*' ! -path 'package/contents/backgrounds/*.jpg' ! -path 'package/contents/backgrounds/*.png' ! -path 'package/contents/backgrounds/*.exr' ! -path 'package/contents/backgrounds/*.ktx' ! -path 'package/contents/models/*.glb' ! -path 'package/contents/assets/*.glb' ! -path 'package/contents/models/*.gltf' ! -path 'package/contents/assets/*.gltf' ! -path 'package/contents/models/*.obj' ! -path 'package/contents/assets/*.obj' ! -path 'package/contents/models/*.bin' ! -path 'package/contents/assets/*.bin' ! -path 'package/contents/models/*.mtl' ! -path 'package/contents/assets/*.mtl' ! -path 'package/contents/models/*.png' ! -path 'package/contents/assets/*.png' ! -path 'package/contents/ui/*/shaders/*.vert' ! -path 'package/contents/ui/*/shaders/*.frag' ! -name '*.qml' ! -name '*.js' ! -name '*.xml' ! -name '*.ui' ! -name '*.json' | head)
  stray=$(find package/contents/locale -type f ! -name '*.mo' 2>/dev/null | head)
  # Shaders fuera de una carpeta shaders/ (aunque el find de arriba ya los
  # rechaza, este gate da el diagnóstico exacto).
  stray_shader=$(find package/contents/ui -type f \( -name '*.vert' -o -name '*.frag' \) ! -path 'package/contents/ui/*/shaders/*' | head)
  if [ -n "$stray_shader" ]; then
    bad "shaders fuera de una carpeta shaders/: $stray_shader"
  elif [ -n "$extra" ]; then
    bad "ficheros fuera del contrato store-only: $extra"
  elif [ -n "$stray" ]; then
    bad "locale: ficheros que no son .mo: $stray"
  else
    note "paquete: solo QML/JS/config/metadata (+locale .mo, +backgrounds jpg/png/exr/ktx, +models/+assets glb/gltf/obj/bin/mtl/png, +shaders vert/frag en carpetas shaders/)"
  fi

  # 7b. los assets incluidos deben viajar: el panorama por defecto y cada ruta de
  # EXAMPLE_PATHS (interior.js es la fuente única de la tabla).
  test -s package/contents/backgrounds/default-360.exr || bad "backgrounds: falta o vacío package/contents/backgrounds/default-360.exr"
  test -s package/contents/backgrounds/default-360.ktx || bad "backgrounds: falta o vacío package/contents/backgrounds/default-360.ktx"
  example_list=$(python3 -c '
import re
src = open("package/contents/ui/domain/common/constants/interior.js", encoding="utf-8").read()
m = re.search(r"const EXAMPLE_PATHS\s*=\s*\[(.*?)\];", src, re.S)
assert m, "EXAMPLE_PATHS missing from interior.js"
for item in m.group(1).split(","):
    path = item.strip().strip(chr(34))
    if path:
        print(path)
') || bad "models: no se pudo leer EXAMPLE_PATHS de interior.js"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -f "package/contents/$rel" ] || bad "models: falta package/contents/$rel (EXAMPLE_PATHS)"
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
for m in re.finditer(r"Qt\.resolvedUrl\(\"(?:\.\./)+((?:models|assets)/[^\"]+)\"\)", (ui / "views/aquarium/AtlantisBubbles.qml").read_text(encoding="utf-8")):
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
') || bad "assets: no se pudieron leer las rutas de los assets"
  # Una lista vacía pasaría el gate sin comparar nada: si una ruta deja de
  # resolverse como '../...', el inventario se queda mudo y el gate miente.
  [ -n "$asset_list" ] || bad "assets: la lista de assets salió VACÍA (¿cambió el formato de las rutas?)"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -f "package/contents/$rel" ] || bad "assets: falta package/contents/$rel (Atlantis/Christmas)"
  done <<<"$asset_list"
}
