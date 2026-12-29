# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Steps 3-6 of scripts/verify.sh: XML/JSON/schema/static checks and bash -n.

verify_check_files() {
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
  # y la escena lee propiedades. Se escanean .qml y .js (menos modelBytes
  # generado) y las expresiones `${...}` de template; un fichero nuevo que lea
  # kcfg crudo (o un exceptuado que empiece a leer otra clave) falla aquí; la
  # tabla de excepciones vive en el script, así que ampliarla es una decisión
  # explícita.
  python3 scripts/check-config-owners.py --self-test || bad "check-config-owners (self-test)"
  python3 scripts/check-config-owners.py || bad "check-config-owners"

  # 5e. shaders GLSL (cualquier carpeta shaders/ bajo package/contents/ui):
  # un CustomMaterial sustituye el pipeline vertex por defecto de Qt Quick 3D.
  # Su vertex debe escribir POSITION (sin ello la malla no dibuja nada, en
  # silencio) y su fragment FRAGCOLOR. Comentarios // o /* */ no cuentan como
  # asignación. El self-test prueba el escáner antes de mirar el árbol.
  python3 scripts/check-shaders.py --self-test || bad "check-shaders (self-test)"
  python3 scripts/check-shaders.py || bad "check-shaders"

  # 5g. propagación de config: toda entrada de main.xml se referencia en
  # package/contents/ui (sin config.ui/modelBytes) y las props raw de Interior
  # se propagan por Cube/ScreenCube/FloorMirrorInterior.
  python3 scripts/check-config-flow.py || bad "check-config-flow"

  # 5h. ciclo de vida de visibilidad: nada de visible=true al cargar (construye
  # las SceneViews en el main thread del arranque y cuelga la sesión; medido en
  # host) y nada de visible=false al cerrar (destruiría las SceneViews que la
  # persistencia templada conserva; los delegates se ocultan por sceneShown).
  python3 scripts/check-visible-lifecycle.py || bad "check-visible-lifecycle"

  # 5f. Tamaño de archivo: >400 líneas permitido solo si la responsabilidad lo
  # justifica; tope duro 790. Se listan los que pasan de 400 como aviso.
  local too_long over400
  readonly LINE_AWK='FNR == 1 { if (NR != 1 && prev > LIMIT) print prevfile ": " prev } { prev = FNR; prevfile = FILENAME } END { if (prev > LIMIT) print prevfile ": " prev }'
  too_long=$(find package/contents/ui scripts tests tools -type f \( -name '*.qml' -o -name '*.js' -o -name '*.py' -o -name '*.sh' \) -exec awk -v LIMIT=790 "$LINE_AWK" {} +)
  if [ -n "$too_long" ]; then
    bad "archivos >790 líneas: $too_long"
  else
    note "límite de líneas: OK (tope 790)"
  fi
  over400=$(find package/contents/ui scripts tests tools -type f \( -name '*.qml' -o -name '*.js' -o -name '*.py' -o -name '*.sh' \) -exec awk -v LIMIT=400 "$LINE_AWK" {} +)
  [ -n "$over400" ] && note "aviso: archivos >400 líneas (justificar): $over400"

  # 6. el arnés debe seguir siendo bash válido
  bash -n scripts/kwin-nested-test.sh && note "kwin-nested-test.sh: sintaxis OK" || bad "kwin-nested-test.sh"
  bash -n scripts/install.sh && note "install.sh: sintaxis OK" || bad "install.sh"
  bash -n scripts/qml-cache.sh && note "qml-cache.sh: sintaxis OK" || bad "qml-cache.sh"
  for lib in scripts/lib/*.sh; do
    [ -e "$lib" ] || continue
    bash -n "$lib" && note "$lib: sintaxis OK" || bad "$lib"
  done
}
