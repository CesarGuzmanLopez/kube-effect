# AGENTS.md: kube-effect

Efecto de escritorio para KWin que dispone los escritorios virtuales sobre un
cubo, en QML puro con QtQuick3D. Id `kube-effect`; el artefacto es
`package/` (KPackage type `KWin/Effect`). Docs en español; código y
comentarios en inglés; `config.ui` en inglés con traducciones en `po/`.
Solo Wayland.

## Requisitos

| Pieza | Mínimo |
|---|---|
| KWin / Plasma | 6.5+ (6.7+ recomendado por las APIs per-screen) |
| Qt | 6.9+, módulo `qt6-quick3d` (+ su paquete declarative/equivalente) |
| assimp | opcional para `qt6-quick3d`: sin él Qt rechaza todo .glb |
| Protocolo | solo Wayland, sin restricción por GPU |

`ProceduralMesh` exige Qt 6.6+; el preset Torus exige Qt 6.9+ con fallback
`#Cube`. Paquetes por distro: ver el README.

## Puesta en marcha

`scripts/install.sh` autodetecta distro y gestor (pacman/apt/dnf/zypper; otra
= lista exacta de paquetes y exit 2), exige KWin 6.5+ y Qt 6.9+, instala las
dependencias, añade el paquete con `kpackagetool6` y escribe
`LowQuality=false` y `kube-effectEnabled=true` en kwinrc (nada más).

```sh
scripts/install.sh             # por usuario
scripts/install.sh --system --yes   # todo el sistema (sudo), sin preguntas
scripts/install.sh --dry-run        # imprime cada comando, no toca nada
```

Flags: `--yes`, `--dry-run`, `--system`, `--no-deps`,
`--ref <tag|branch>`. Corre desde el checkout o pipeado (`curl | bash` del
repo). Sigue la rama por defecto: re-ejecutar actualiza (`--upgrade`). Sin
checkout trae el fuente a un `mktemp -d` con trap, nunca al directorio
actual; stdin nunca se lee (prompts y sudo van por `/dev/tty`).

A mano:

```sh
kpackagetool6 --type KWin/Effect --install package/
```

Activar: Preferencias del sistema → Efectos del escritorio → activar **Kube
Effect**, desactivar el **Cubo** integrado (también registra Meta+C) y pulsar
**Meta+C**.

Dos trampas que cuestan una hora:
- KWin cachea el QML por proceso compositor: tras cambiar QML hay que
  reiniciar KWin; recargar el efecto no basta.
- Reinstalar el paquete no carga el efecto:
  `qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect kube-effect`
  y confirmar con `isEffectLoaded`.

## Verificar

`scripts/verify.sh` (exit 0 = verde; `--fix` aplica qmlformat):

1. `qmllint`: errores fuera; warnings solo en `import unused-imports
   id-shadows-member property-override unresolved-type`. `unqualified` y
   `missing-property` no se admiten (se silencian con `qmllint disable` en
   el sitio). Corre con `-I tools/kwin-stub`.
2. `qmlformat` (IndentWidth=2, `.qmlformat.ini`).
3. `xmllint` de `config.ui` y `main.xml`.
4. JSON de `metadata.json`.
5. `check-schema.py` (contratos de abajo; Python 3.11+).
5b. `hunt-free-vars.py`: variables libres y TDZ en cuerpos JS (qmllint no
   modela el ámbito local; una ReferenceError congela la escena en silencio).
5c. `check-qml-keys.py`: `Keys.on<Nombre>Pressed/Released` solo con teclas
   documentadas (no hay señal por letra).
5d. `check-config-owners.py`: `effect.configuration` solo se lee en
   `ScreenCube.qml` y en las excepciones declaradas, clave a clave, dentro
   del script. Un fichero nuevo que lea kcfg crudo falla.
6. `bash -n` de `kwin-nested-test.sh`, `kube-preset.sh` e `install.sh`.
7. store-only: `package/` solo QML/JS/XML/UI/JSON + `.mo` + assets
   binarios declarados.
7b/7c. los assets viajan: el panorama por defecto y cada ruta de
   `EXAMPLE_PATHS`/`FISH_POOL`/`GRASS_PATHS`/`ROCK_PATHS`/
   `CORAL_PATHS`/`CHRISTMAS_PROPS` + agua/suelo.
8. `qmltestrunner -input tests/` (lógica pura, offscreen).
9. i18n: 6 locales `.mo` al día, `msgfmt --check`, 0 fuzzy/untranslated y
   `msgcmp` contra un pot fresco.
9b. `modelBytes.js` al día (se regenera y compara; commitéalo si cambia).
9c. aviso de assimp ausente (no falla la batería).
10. `reuse lint` (anotaciones en `REUSE.toml`, no viaja en `package/`).

`verify.sh` define `QT6_BIN` (binarios de Qt; default el directorio de
`qmllint`/`qmltestrunner`) y `QML_IMPORT` (imports QML; default el de la
instalación de Qt); defínelas si Qt vive en otro lado.

**Alcance de la suite**: `tests/tst_*.qml` solo ejercita lógica pura (Boids,
contención, soak 60 s, arcos/tapas, glTF, fit, defaults y resolvers); no
ejecuta componentes QML ni el API de KWin. El verde de la suite no sustituye
`hunt-free-vars.py` ni la prueba en el anidado; el journal del compositor es
la fuente de verdad para ReferenceError/TypeError. Guardas que la suite no
cubre: `QtObject` inline borra tipos para qmllint; `hunt-free-vars.py` no
modela cuerpos de handlers QML (`onLoaded:`/`onStatusChanged:`); extraer un
componente deja refs cruzadas (`item.*` contra props del destino).

**Visor de sólidos** `scripts/view-solid.qml`: renderiza una forma con los
mismos generadores de `Cube.qml` y guarda un PNG. Exige sesión gráfica (GL),
no corre bajo `qmltestrunner` (no viaja en `package/`):

```sh
qml scripts/view-solid.qml -- solid.png globe 8
```

## Arnés anidado

`scripts/kwin-nested-test.sh`: KWin anidado 1600x900 como instalación limpia
(kwinrc de fábrica, apps por cara, plasmashell, D-Bus/XDG aislados bajo
`$TMPDIR`). Meta+C no llega (el host lo retiene): usa **Meta+Shift+C**
(`KUBE_NESTED_SHORTCUT`).

Flags: `--no-plasma`, `--no-apps`, `--all`, `--with-plasma`,
`--no-test-wallpaper`, `--no-follow`, `--help`. No toma capturas.

Variables: `KUBE_NESTED_DESKTOPS`, `KUBE_NESTED_CONFIG=clean|host`,
`KUBE_NESTED_INHERIT_EFFECT_SECTION=1`, `KUBE_NESTED_WALLPAPER`,
`KUBE_NESTED_APPS`, `KUBE_NESTED_LOG_RULES`, `KUBE_NESTED_WAYLAND_DEBUG=1`,
`KUBE_NESTED_IMPORT_TRACE=1`, `KUBE_NESTED_KEEP_EFFECTS`,
`KUBE_NESTED_OUTPUTS` (salidas extra, def. 1).

Journal: `journalctl --user
_PID=$(cat "$TMPDIR"/kube-effect-nested-$(id -u)/nested.pid)`.

## i18n

Fuente inglés (`config.ui` + `i18nd`/`i18ndc` en QML), dominio
`kwin_effect_kube_effect`, 6 locales: es fr zh_CN ja de pt_BR.

```sh
python3 scripts/i18n.py extract   # po/messages.pot
python3 scripts/i18n.py build     # po/*.po → .mo (msgfmt --check)
```

Flujo: editar strings → extract → msgmerge sobre `po/*.po` → build →
`verify.sh`. Los `.mo` nunca se editan a mano.

## Sonar

Gate local en `http://localhost:9000` (instancia compartida),
`sonar-project.properties` con `sonar.sources=package,scripts`.

```sh
SONAR_TOKEN=$(<.sonar-token) sonar-scanner \
  -Dsonar.projectVersion=$(jq -r '.KPlugin.Version' package/metadata.json)
```

`.sonar-token` y `.sonar-admin-pass` están gitignored; nunca imprimir el
token.

## Build & release

`scripts/build-release.sh` (tras `verify.sh`, valida `KPlugin.Id`
`[A-Za-z0-9._-]` antes del `rm -rf`/`tar`) empaqueta
`dist/kube-effect-<version>.tar.gz` (carpeta `kube-effect/` con
`metadata.json` + `contents/`). CI: `verify.yml` (dev/PRs) corre
`verify.sh`; `release.yml` (push a main) verify → build → release.

## Estructura del repo

| Ruta | Qué |
|---|---|
| `package/metadata.json` | `KPackageStructure=KWin/Effect`, `X-Plasma-API=declarativescript`, `X-KDE-ConfigModule=kcm_kwin4_genericscripted`, `X-KWin-Config-TranslationDomain`; `KPlugin.Version` es la fuente del `versionLabel` |
| `package/contents/config/main.xml` | esquema KConfigXT (entries, ranges, enums, defaults) |
| `package/contents/ui/config.ui` | KCM genérico: 6 pestañas, un widget `kcfg_*` por entry, stacks por choice, sin lógica propia |
| `package/contents/ui/` | escena: `main.qml` (único entry point de KWin) + `modelBytes.js` (generado) + `domain/` (JS puro), `scene/` (nodos QML), `views/` (composición por feature) |
| `package/contents/backgrounds/` | HDRI `default-360.exr` (fondo de fábrica, Poly Haven CC0; `.jpg` es preview), texturas y sprites |
| `package/contents/examples/` | `.glb` de ejemplo, pool Atlantis (`FISH_POOL`), flora y props `xmas/`; `scripts/gen-model-bytes.py` vuelca clips a `modelBytes.js` |
| `package/contents/locale/<lang>/LC_MESSAGES/*.mo` | catálogos generados, 6 idiomas |
| `scripts/` | install, verify, i18n, kube-preset, arnés, visor, generadores |
| `tests/` | `qmltestrunner` (lógica pura) |
| `tools/kwin-stub/` | stub de lint de `org.kde.kwin` (no viaja en `package/`) |
| `po/` | fuentes de traducción |
| `docs/` | capturas y atribuciones |

Dirección de dependencias: `views → scene/model`; `scene → views/interior`
solo vía `Cube`/`FloorMirror` (al interior como propiedad/tipo); `domain`
no importa QML de escena. Imports QML entre carpetas por directorio
(`import "../cube"`); los JS por fichero. Las rutas de assets
(`Qt.resolvedUrl`, `Loader.source`) se resuelven desde la carpeta del QML
que las declara.

## Contratos (`check-schema.py`)

- Cada entry tiene exactamente un widget `kcfg_*` y viceversa; la clase de
  widget casa con el tipo del entry; cada entry vive en un `<group>`.
- Un `kcfg_*` cuelga de una sola página: un control condicionado por un enum
  va en la página del stack de ese enum, nunca duplicado.
- Los módulos de `domain/common/constants/` (fachada `core.js`) reflejan
  `main.xml`: mismos nombres de enum, orden e índices 0..n-1. Defaults Enum
  válidos entre sus choices.
- Combos Enum en orden; cada combo sobre un QStackedWidget tiene una página por
  choice y la página i menciona el choice i; `<connections>` referencian
  widgets existentes.
- Defaults NO-enum: coinciden con la constante `DEFAULT_<ENTRY>` /
  `<ENTRY>_DEFAULT` del módulo que la define (alias en
  `DEFAULT_CONSTANT_ALIASES`). Sin constante, la entry no se valida: no
  borrar `DEFAULT_*` en uso.
- `versionLabel` == `"kube-effect "` + `KPlugin.Version`.
- `effect.configuration` se lee en `ScreenCube.qml` (dueño) y solo en las
  excepciones documentadas de `check-config-owners.py`; el resto de la escena
  consume propiedades, y todo Bool pasa por `Constants.flag(raw, default)`
  (true solo para `true`, false solo para `false`).

Enums (índices 0..n; append-last: KConfigXT guarda enteros y los valores
existentes nunca se mueven):

| Enum | Choices (índice) | Default |
|---|---|---|
| `Shape` | Polygon=0, Cylinder=1, Globe=2, Star=3 | Polygon |
| `Background` | Color=0, Image=1, Gradient=2, Video=3 | Image |
| `InteriorSource` | Off=0, Model=1, Image=2, Shape=3, Atlantis=4, Christmas=5 | Atlantis |
| `ModelExample` | None=0, Melatonin=1, Clownfish=2, Fox=3 | Fox |
| `Preset` | None=0, Classic=1, Glued=2, Cylinder=3, Atlantis=4, Snow=5, Custom=6 | None |
| `InteriorObject` | Off=0, Torus=1 | Off |
| `CapTopContent` / `CapBottomContent` | Color=0, Gradient=1, Image=2, Background=3 | Color |

Lados de tapa: `CapTop` (norte) y `CapBottom` (sur) comparten
nombres/orden/índices y un solo juego de resolvers alimenta ambos lados.

## Invariantes (un cambio puede romperlos)

- **Los escritorios nunca se cruzan**: el plegado invertido comparte solo la
  arista con su vecino; el plegado por punta solo el vértice interior; cada
  panel en su sector. `tests/tst_starCrossing.qml` es el gate (SAT sobre
  triángulos reales en 3,4,5,6,7,8,10).
- **Gap = separación real en toda forma**: `CubeFaceDisplacement` >0 separa,
  0 pega. Los negativos valen 0 salvo en el polígono (que solapa); cilindro,
  globo y estrella recortan negativos a 0 porque su ranura mide W + g.
- **Globo**: radio R = N(W+g)/2π (con 1 escritorio el gap se ignora, R =
  W/2π); una banda por escritorio; el anillo polar es continuo y cierra sobre
  las rendijas; la ALTURA del interior es la de la banda
  `globeBandHalfHeight(R, share)` = R·(1 − `GlobeCapShare`/100), no el
  radio. `GlobeCapShare` (Int 0..90, fábrica 35) es el % del área de la
  esfera de los dos casquetes; solo tapas/plato/espejo leen el radio.
- **Estrella** (`starGeometry.js` es la única fuente): con 3-4 escritorios y
  N impar, V invertida sobre el anillo plegado; con N par ≥ 6, layout por punta
  (un escritorio por punta, contorno 2N con `R_out`/`R_in = k·R_out`, k =
  `StarPointDepth`/100, Int 40..95, fábrica 70). La tapa y el suelo siguen el
  muro, no un disco (polígono 2N en punta; engranaje 4N/2N en el plegado).
  El tanque usa el muro menos `STAR_WALL_MARGIN`; agua/flora/peces viven en
  el núcleo y las puntas quedan secas.
- **Tapas**: cada lado solo con sus claves `CapTop*`/`CapBottom*`; en el
  globo la imagen es panorama equirectangular y cada lado lleva su banda polar;
  `Background` (append-only) es continuidad opcional, nunca de fábrica.
- **Suelo** (`floorGeometry.js` es la fuente única): el plano queda
  `FloorDistance` px bajo `-wallHalfHeight` (mínimo 1 px); `FloorSize`
  escala la huella (mínimo 100 %). El espejo comparte la malla real de tapas y
  nunca sobresale del tapete. `tankFootprint`: disco en tambor/globo (el del
  globo encogido por `GLOBE_TANK_INSET` 0.985), engranaje 2N en plegado,
  polígono 2N en punta.
- **`Cube.wallRadius`/`wallHalfHeight`** (`wallGeometry.js`) son la única
  fuente de tamaño del interior; agua, lecho, flora, burbujas, peces, nieve y
  luces solo leen esos dos (más la banda del globo).
- **Presets**: precedencia clave a clave usuario → fábrica → manual.
  `PresetName` lee un JSON en
  `${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/<nombre>.json`
  con exactamente las ocho claves del overlay (Shape, CubeFaceDisplacement,
  DistanceFactor, CapTop, CapBottom, Background, InteriorSource, Floor).
  `scripts/kube-preset.sh` gestiona estos archivos (list/show/save/load/delete).
- **Calidad**: `LowQuality=false` de fábrica; la variante efectiva es
  `lowQualityEffective(requested, modelFailed)`. Un fallo de carga vuelca a
  sprite/simple un turno de bucle después (un Loader no borra su propio
  delegate), una vez por activación por subsistema, con línea `kube-effect:`.
- **Teclas de cámara**: mantener = `CAMERA_KEY_HOLD_HZ` (8) pasos/s (40°/s)
  tras el primer paso; combinan (h+k diagonal, h+l se anula, h+Arriba gira y
  hace zoom); pulsación corta = un paso de `CAMERA_KEY_STEP_DEG` (5°) o
  `CAMERA_ZOOM_STEP` (0.85^pasos en el zoom).

Defaults de fábrica relevantes (fuente única: `main.xml`): forma Polygon;
`Background=Image` con `SkyBox` vacío → HDRI incluido;
`CubeFaceDisplacement=0`; `Floor=true` con `FloorOpacity=0` (espejo
puro); `WindowLayering=false`, `WindowLayerDeform=true`,
`WindowLayerPlateOpacity=0`; `FaceOpacity=1`,
`FaceRotationOpacity`/`WindowLayerRotationOpacity=0.3`;
`CapTopOpacity`/`CapBottomOpacity=60`; `InteriorSpin=false`,
`InteriorSource=Atlantis`, `ModelExample=Fox`, `ModelScale=0.8`,
`AtlantisFishCount=7`, `AtlantisFishSize=9`, `AtlantisFishSpeed=1.0`.

`Cube.volumeClosed` (gate del interior y de las tapas) es cierto solo donde
el sólido cierra: Polygon 3+, tambor siempre, Star 3+, Globe con malla; falso
en la hoja plana y en Star con 1-2 escritorios (el acuario y la bola de nieve
no pintan nada).

## Teclas y atajos

| Tecla | Efecto |
|---|---|
| Meta+C | abrir/cerrar (reasignable; Meta+Shift+C en el anidado) |
| h / l | girar a izquierda / derecha |
| j / k | inclinar abajo / arriba |
| Izquierda / Derecha | escritorio anterior / siguiente (cicla caras reales; para en los bordes de una forma limitada) |
| Arriba / Abajo | zoom acercar / alejar (dentro de minRadius/maxRadius) |
| Intro / Espacio | centrar en el escritorio seleccionado |
| Esc | cerrar |

h/l/j/k y Arriba/Abajo son estado mantenido, no pulsaciones:
`Keys.onPressed/onReleased` marcan el eje en `setKeyHeld` (ignorando
`isAutoRepeat`); un `FrameAnimation` llama a `keyTick(dt)` mientras haya
eje pulsado y `effect.activated`. Izquierda/Derecha son pasos discretos
(`Keys.onLeftPressed`/`onRightPressed`). El estado se limpia al cerrar y al
destruir el controlador.

## Pitfalls

- **Error JS en un cuerpo QML congela la escena en silencio** (QML registra y
  sigue): gate `hunt-free-vars.py` + journal del anidado.
- **`Keys.on<Letra>Pressed` no existe**: el adjunto `Keys` no tiene señal
  por letra; un `onJPressed` deja el efecto sin cargar. Gate
  `check-qml-keys.py`.
- **KWin cachea el QML por proceso compositor**: reiniciar KWin, no recargar.
- **Reinstalar no carga el efecto**: `qdbus6 org.kde.KWin /Effects
  org.kde.kwin.Effects.loadEffect kube-effect` + `isEffectLoaded`.
- **assimp opcional**: sin él Qt rechaza todo .glb. `pacman -S assimp` /
  `dnf install assimp` / `apt install libassimp5` / `zypper install
  libassimp6`.
- **glTF de terceros**: meshopt, KTX2 y rotaciones normalizadas no los lee
  `gltfAnimation.js` (solo float32): re-decodificar antes de incluir.
- **XHR file://**: modelos de usuario y presets necesitan
  `QML_XHR_ALLOW_FILE_READ=1` (`~/.config/environment.d/kube-effect.conf`
  + re-login); los incluidos no (viajan en `modelBytes.js`).
- **`RuntimeLoader` puede dar Success antes de conectar `Connections`**:
  `InteriorModel` llama `runReady()` también desde `Component.onCompleted`.
- **Tick del nado**: reloj único de `Interior` (16 ms con ≤7 peces, 33 ms
  con más; Boids cada 2 ticks con >12). Solo líder, efecto visible y pantalla
  dibujada.
- **Degradación por versión**: `ProceduralMesh` Qt 6.6+; Torus Qt 6.9+ con
  fallback `#Cube`; APIs per-screen KWin 6.7+ (fallback en 6.5-6.6).

## Licencia

Código, configuración, docs, capturas y texturas procedurales propias:
GPL-3.0-or-later (Cesar Guzman). Los archivos derivados del ejemplo QML de KDE
conservan el copyright de Vlad Zahorodnii y van con la misma licencia. Assets
externos: CC0-1.0 o CC BY 4.0, con atribución en `REUSE.toml`,
`docs/ATTRIBUTIONS.md` y los README; `metadata.json` declara
`GPL-3.0-or-later AND CC0-1.0 AND CC-BY-4.0`.
