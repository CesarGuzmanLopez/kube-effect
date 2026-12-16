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

`scripts/install.sh` autodetecta distro y gestor — pacman (arch, archarm,
manjaro, endeavouros, garuda, artix, cachyos), apt (debian, ubuntu,
linuxmint, pop, neon, kde-neon, kali, zorin, elementary, mx), dnf (fedora,
nobara, rhel, rocky, almalinux, centos), zypper (opensuse*, suse, sles,
tumbleweed, opensuse-slowroll) — otra = lista exacta de paquetes y exit 2.
Exige KWin 6.5+ y Qt 6.9+, instala las dependencias, añade el paquete con
`kpackagetool6` y escribe TRES claves kwinrc: `[Effect-kube-effect]
LowQuality=false`, `[Plugins] kube-effectEnabled=true` y `[Plugins]
cubeEnabled=false` (apaga el Cubo integrado; ninguna otra clave se toca).
Después, best-effort: `qdbus6 org.kde.KWin /KWin reconfigure`; crea
`~/.config/environment.d/kube-effect.conf` (`/etc/xdg/environment.d/...` en
`--system`) con `QML_XHR_ALLOW_FILE_READ=1`; y precompila la caché QML local
(opcional, `scripts/qml-cache.sh`; `KUBE_NO_CACHE=1` lo salta).

```sh
scripts/install.sh             # por usuario
scripts/install.sh --system --yes   # todo el sistema (sudo), sin preguntas
scripts/install.sh --dry-run        # imprime cada comando, no toca nada
```

Flags: `--yes`, `--dry-run`, `--system`, `--no-deps`,
`--ref <tag|branch>`. Corre desde el checkout o pipeado (`curl | bash` del
repo, con un bloque bootstrap que solo parsea flags y trae el árbol). Sigue
la rama por defecto: re-ejecutar actualiza (`--upgrade`). Sin checkout trae
el fuente a un `mktemp -d` con trap, nunca al directorio actual; stdin nunca
se lee (prompts y sudo van por `/dev/tty`).

Env: `KUBE_NO_CACHE=1` salta la precompilación QML; `QMLCACHEGEN`/`QML_IMPORT`
son overrides de detección de `qml-cache.sh`; `KUBE_SRC`/`KUBE_REF` fijan el
árbol local o el tag/branch (equivale a `--ref`).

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
5e. `check-shaders.py`: cada `.vert` de cualquier carpeta `*/shaders/` escribe
   `POSITION` en `MAIN()` y cada `.frag` escribe `FRAGCOLOR` (un vertex
   shader propio que no escribe `POSITION` no dibuja nada y Qt no avisa).
5f. límite de líneas: tope duro 790 por fichero; >400 pasa como aviso y debe
   justificarse (responsabilidad única).
5g. `check-config-flow.py`: toda entry de `main.xml` se referencia en
   `package/contents/ui` (sin `config.ui`/`modelBytes`), los 45 inputs raw de
   `Interior.qml` se propagan por `Cube`/`ScreenCube`/`FloorMirrorInterior` y
   los `USER_PRESET_*` de `presets.js` casan con `CORE_KEYS`/`OPTIONAL_KEYS`
   del helper y con `main.xml`.
6. `bash -n` de `install.sh`, `qml-cache.sh`, `kube-preset.sh`,
   `kwin-nested-test.sh` y de TODOS los `.sh` de `scripts/lib/`.
7. store-only: `package/` solo QML/JS/XML/UI/JSON + `.mo` + assets
   binarios declarados + shaders `.vert`/`.frag` solo bajo cualquier carpeta
   `*/shaders/` de `package/contents/ui/`.
7b/7c. los assets viajan: el panorama por defecto y cada ruta de
   `EXAMPLE_PATHS`/`FISH_POOL`/`GRASS_PATHS`/`ROCK_PATHS`/
   `CORAL_PATHS`/`CHRISTMAS_PROPS` + agua/suelo.
8. `qmltestrunner -input tests/` (lógica pura, offscreen).
9. i18n: 6 locales `.mo` al día, `msgfmt --check`, 0 fuzzy/untranslated y
   `msgcmp` contra un pot fresco.
9b. `modelBytes.js` (fachada) + 28 chunks en `modelBytes/` al día (se
   regeneran y comparan fachada + chunks; commitéalos si cambian).
9c. aviso de assimp ausente (no falla la batería).
10. `reuse lint` (anotaciones en `REUSE.toml`, no viaja en `package/`).

Qt6 se autodetecta (PATH, `qmake6`/`qtpaths6` y prefijos multi-distro, con
verificación de versión 6). `QT6_BIN` (dir de `qmllint`/`qmlformat`/
`qmltestrunner`) y `QML_IMPORT` (dir de imports QML) son overrides; defínelos
si Qt vive en otro lado.

El paso 8 (la suite) solo ejercita lógica pura y no sustituye la prueba real
del efecto; ver `## Pruebas`.

## Pruebas

### Quién prueba qué

| Qué | Quién | Herramienta |
|---|---|---|
| Lógica pura (Boids, contención, soak 60 s, arcos/tapas, glTF, fit, defaults, resolvers) | agente | `verify.sh` paso 8 (`tests/tst_*.qml` con `qmltestrunner`) |
| Geometría de sólidos (huella, tapas, gap, muro) | agente | `scripts/view-solid.qml` (PNG) |
| Carga real del efecto en el compositor | agente | `scripts/kwin-nested-test.sh` + journal del anidado |
| Aspecto y comportamiento en pantalla | usuario | arnés anidado, a mano, sin capturas |

### Prueba visual del usuario

`scripts/kwin-nested-test.sh` monta un KWin anidado en una ventana 1600x900
como instalación limpia de Plasma: kwinrc de fábrica, 3 escritorios virtuales,
una app por cara, plasmashell opcional, D-Bus y XDG aislados bajo `$TMPDIR`, y
el efecto instalado en una data temporal (no en `~/.local/share`). Todo el
árbol vive en `$TMPDIR/kube-effect-nested-$(id -u)` y se reusa entre
lanzamientos.

Atajo: dentro del anidado Meta+C no llega (el host lo retiene como atajo
global); el arnés registra **Meta+Shift+C** (`KUBE_NESTED_SHORTCUT`).

El wallpaper de prueba direccional (`KUBE_NESTED_WALLPAPER=test`) dibuja
cuadrícula cada 100 px, cuadrante magenta y marco en la esquina superior
izquierda, y flecha ARRIBA. Valida el mapeo de cada cara: la cuadrícula y el
cuadrante magenta deben quedar en la esquina superior izquierda de la cara; si
salen espejados o girados, esa cara mapea la textura al revés. La app de cada
escritorio solo debe verse en la cara de ese escritorio (Plasma no admite un
wallpaper por escritorio, así que la cara se reconoce por su app).

Flags: `--no-plasma`, `--no-apps`, `--all`, `--with-plasma`,
`--no-test-wallpaper`, `--no-follow`, `--help`.

Variables que importan:

| Variable | Efecto |
|---|---|
| `KUBE_NESTED_DESKTOPS` | escritorios/caras (def. 3) |
| `KUBE_NESTED_CONFIG=clean\|host` | config de fábrica (def.) o copia del kwinrc del host |
| `KUBE_NESTED_INHERIT_EFFECT_SECTION=1` | hereda `[Effect-kube-effect]` del host |
| `KUBE_NESTED_WALLPAPER=test\|system\|ruta` | wallpaper de prueba, del sistema o imagen concreta |
| `KUBE_NESTED_APPS` | apps repartidas entre caras (def. `konsole dolphin kate`) |
| `KUBE_NESTED_SHORTCUT` | atajo del cubo (def. `Meta+Shift+C`) |
| `KUBE_NESTED_LOG_RULES` | `QT_LOGGING_RULES` del anidado |
| `KUBE_NESTED_WAYLAND_DEBUG=1` | vuelca el protocolo Wayland (solo para cazar deadlocks) |
| `KUBE_NESTED_IMPORT_TRACE=1` | deja `QML_IMPORT_TRACE=1` (depurar imports) |
| `KUBE_NESTED_KEEP_EFFECTS` | en modo host, efectos que se conservan (def. ninguno) |
| `KUBE_NESTED_OUTPUTS` | salidas del anidado (def. 1; cada salida es otra ventana) |

Parar: `kill <pid>` (el pid que imprime el resumen) o Ctrl+C. Logs, bus, pid y
addr quedan en `$TMPDIR/kube-effect-nested-$(id -u)`: `nested.log`,
`plasma.log`, `nested.pid` y `nested.addr` (dirección del bus D-Bus).

Comprobar la carga desde el host sin adivinar:

```sh
busctl --address="$(cat "$TMPDIR"/kube-effect-nested-$(id -u)/nested.addr)" \
  call org.kde.KWin /Effects org.kde.kwin.Effects isEffectLoaded s kube-effect
```

El journal del compositor:
`journalctl --user _PID=$(cat
"$TMPDIR"/kube-effect-nested-$(id -u)/nested.pid)`.

El script **no** saca capturas: las pruebas las hace el usuario directamente en
la ventana anidada.

### Prueba de geometría del agente

`scripts/view-solid.qml` renderiza una forma con los mismos generadores que
`Cube.qml` y guarda un PNG:

```sh
qml scripts/view-solid.qml -- solid.png <shape> <desktops> [layers 0|1] [StarPointDepth]
```

`shape`: `polygon` | `cylinder` | `star` | `globe`. `layers=1` superpone los
quads del window-layer de tres caras (se ignora en globo, estrella y hoja
plana). El 5º
argumento es `StarPointDepth` (40..95, default del esquema):

```sh
qml scripts/view-solid.qml -- star.png star 8 0 40
```

Exige sesión gráfica con GL y no corre bajo `qmltestrunner`; no viaja en
`package/`. En el PNG se mira la huella del suelo, las tapas, el gap y el muro,
y que ningún triángulo quede fuera del contorno de la forma.

### Orden de pruebas antes de un commit

1. `verify.sh` verde (ver `## Verificar`).
2. Arnés anidado que imprima `efecto kube-effect CARGADO`.
3. `isEffectLoaded` por `busctl` devolviendo `b true`.
4. `grep` del journal del anidado por
   `Cannot assign|ReferenceError|TypeError|is not defined|Unable to assign|kube-effect:`
   sin coincidencias.
5. Visor si cambió la geometría.
6. Prueba visual del usuario cuando cambie el render.
7. Sonar Quality Gate OK (opcional; solo si usas la instancia local de Sonar).

No cuenta como prueba: la suite verde sola, qmllint o Sonar aprobando (no
modelan la instanciación de QML), ni "compila". Por eso la fuente de verdad es
el journal del anidado: qmllint no modela el ámbito local (`QtObject` inline
borra tipos), `hunt-free-vars.py` no entra en cuerpos de handlers QML
(`onLoaded:`/`onStatusChanged:`) y extraer un componente deja refs cruzadas
(`item.*` contra props del destino). El agente no toma capturas ni afirma
haber visto la escena.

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
| `package/contents/ui/` | escena: `main.qml` (único entry point de KWin) + `modelBytes.js` (fachada generada) + `modelBytes/` (chunks generados) + `domain/` (JS puro), `scene/` (nodos QML), `views/` (composición por feature) |
| `package/contents/ui/scene/shaders/` + `views/aquarium/shaders/` | shaders GLSL de `CustomMaterial`: Atlantis (`water.vert`/`water.frag`), wobble (`wobble.vert`/`wobble.frag`) y burn (`burn.vert`/`burn.frag`); únicos `.vert`/`.frag` que admite el gate store-only (bajo cualquier `*/shaders/`) |
| `package/contents/backgrounds/` | HDRI `default-360.exr` (fondo de fábrica, Poly Haven CC0; `.jpg` es preview), texturas y sprites |
| `package/contents/models/` | los `.glb` de `ModelExample` (melatonina, clownfish, fox), vía `EXAMPLE_PATHS` en `domain/common/constants/interior.js` |
| `package/contents/assets/aquarium/` | pool Atlantis (`FISH_POOL` en `atlantisConstants.js`), flora/rocas/corales (`GRASS_PATHS`/`ROCK_PATHS`/`CORAL_PATHS` en `atlantisFlora.js`), `bubble-1.png` (`AtlantisBubbles.qml`) |
| `package/contents/assets/christmas/` | props de la bola de nieve (`XMAS_DIR`/`CHRISTMAS_PROPS` en `christmasConstants.js`) |
| `package/contents/assets/README.js` | el contrato del layout de assets (qué carpeta lee cada consumidor); `scripts/gen-model-bytes.py` vuelca los clips a `modelBytes.js` (fachada) + `modelBytes/chunk_NN.js` |
| `package/contents/locale/<lang>/LC_MESSAGES/*.mo` | catálogos generados, 6 idiomas |
| `scripts/` | `install.sh` (con bootstrap pipeado), `verify.sh`, `qml-cache.sh`, `kube-preset.sh`, arnés, visor, generadores y gates python (`check-*.py`, `hunt-free-vars.py`) |
| `scripts/lib/` | librerías de install (`install-*.sh`), verify (`verify-*.sh`), arnés (`kwin-nested-*.sh`), preset (`kube-preset-helper.py`) y helpers de gates (`schema_*.py`, `free_vars_*.py`, `modelbytes_emit.py`) |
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
| `BackgroundImageLayout` | Equirect=0, Flat=1 | Equirect |
| `BackgroundImageFit` | Cover=0, Contain=1, Stretch=2 | Cover |
| `BackgroundGradientType` | LinearVertical=0, LinearHorizontal=1, Radial=2 | LinearVertical |
| `BackgroundGradientRotation` | Fixed=0, FollowCube=1, FollowCubeInverse=2 | Fixed |
| `InteriorSource` | Off=0, Model=1, Image=2, Shape=3, Atlantis=4, Christmas=5 | Atlantis |
| `ModelExample` | None=0, Melatonin=1, Clownfish=2, Fox=3 | Fox |
| `Preset` | None=0, Classic=1, Glued=2, Cylinder=3, Atlantis=4, Snow=5, Custom=6 | None |
| `InteriorObject` | Off=0, Torus=1 | Off |
| `InteriorImageFacing` | Billboard=0, Rigid=1 | Billboard |
| `InteriorFrame` | Solid=0, View=1, Fixed=2 | Solid |
| `InteriorAnchorX` | Center=0, Left=1, Right=2 | Center |
| `InteriorAnchorY` | Center=0, Floor=1, Ceiling=2 | Center |
| `InteriorOffsetXUnits` / `InteriorOffsetYUnits` | Percent=0, Pixels=1 | Percent |
| `InteriorSide` | Auto=0, Behind=1, Front=2 | Auto |
| `CapTopContent` / `CapBottomContent` | Color=0, Gradient=1, Image=2, Background=3 | Color |
| `CapTopGradientType` / `CapBottomGradientType` | LinearVertical=0, LinearHorizontal=1, Radial=2 | LinearVertical |
| `CapTopImageFit` / `CapBottomImageFit` | Cover=0, Contain=1, Stretch=2 | Cover |
| `Transition` | None=0, Glide=1, Fold=2, Burn=3, Slide=4, Zoom=5 | Glide |
| `DesktopLabelPosition` | Top=0, Center=1, Bottom=2 | Top |
| `EdgeAction` | None=0, ToggleCube=1, PreviousDesktop=2, NextDesktop=3 | None |
| `EdgeSide` | Top=0, Bottom=1, Left=2, Right=3 | Left |
| `ChristmasLightMode` | Steady=0, Blink=1, Chase=2, Twinkle=3 | Chase |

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
- **Losa de ventana** (`WindowLayerThickness`, Int 0..120, fábrica 24;
  0 = ventanas planas): cada capa de ventana en cualquier forma, con gate =
  `WindowLayering` genera quads (la losa vive dentro de LayerQuad; sin capas
  3D no hay losa y el escritorio queda plano en z=0). La trasera del quad
  vive en la profundidad por rank (`slabDepthOut`: `layerDepthOut` + una t
  por rank); la frontal crece +t sobre ella (misma captura y material, sin
  tinte). El paso entre traseras es `fittedGap`+t, con la separación
  frontal→trasera vecina = `fittedGap`. `fittedGap` limita SOLO la escalera
  de traseras: la trasera más externa queda en `LAYER_DEPTH_CAP`+epsilon y
  la frontal suma t encima, así que el punto más avanzado es
  `(maxRank+1)*(fittedGap+t)+t` y puede superar el tope (414 px con t=24 y
  10 ventanas; 2670 px con t=120 y 20). En un quad plano la frontal es el
  `#Rectangle` en (0,0,t) y las 4 paredes comparten la MISMA `Texture` de la
  frontal (una sola captura por capa) con UVs propias por arista calculadas
  por `slabWallGeometry`, así el recorte calibrado (`bboxToUv`) se compone
  igual que en las caras; la franja de t px junto al borde va doblada 1:1 y
  sombreada en gris 0.55 (`#8c8c8c`; espejo 0.55), con normales y winding
  hacia fuera. En un quad `bent` (esfera/cilindro/estrella) la frontal es el
  patch desplazado por sus normales (`patchOffset`) y las paredes el rim
  extrudo de su contorno (`edgeRimPatch`), ambos con la misma captura; el
  rim bent NO es una franja plegada: copia el UV de cada extremo y repite una
  línea de 1 px de la captura a lo largo de t. En el pliegue de la estrella
  el borde x=0 compartido por las dos mitades se omite (no dos paredes
  coincidentes con normales opuestas). Color fijo opcional:
  `WindowLayerEdgeColorOn` (Bool, fábrica off) + `WindowLayerEdgeColor`
  (Color, fábrica `#8c8c8c`) pintan las paredes/rim con un color plano sin
  muestrear la captura (alfa del espejo preservado). El canto (paredes y rim)
  es SIEMPRE `alphaMode: Blend`, nunca Mask ni cutoff: hereda la opacidad de
  la ventana (`layerOpacity`, 1 en reposo) y se atenúa al girar igual que
  ella, sin recortar agujeros en la franja plegada; la frontal y la trasera
  conservan su Mask/Blend y su `alphaCutoff`. Escritura de profundidad
  (`WindowLayerEdgeSolid`, Bool, fábrica true): cada pared/rim escribe
  profundidad (`Material.AlwaysDepthDraw`) para tapar el fondo y el lado
  opuesto de la capa y leerse como bloque sólido; off SOLO deja de escribir
  profundidad: el canto sigue mezclando sobre lo de atrás y no es
  "íntegramente translúcido". Con la escritura activa un fragmento alfa 0
  también escribe profundidad y puede ocultar lo de atrás durante el giro.
  La frontal y la trasera NO escriben profundidad al mezclar, así la
  transparencia real de la ventana sigue visible. Escribir profundidad en
  superficies mezcladas puede reordenar quads apilados muy juntos y tapar
  contenido del espejo del suelo: por eso es un interruptor. El espejo de
  quad copia la losa completa (frontal, trasera, paredes y rim), rim y
  paredes con el mismo interruptor y compartiendo la misma captura; el rim
  bent del espejo no lleva tinte (la pared plana sí conserva el 0.55). No
  entra en presets ni en el JSON de usuario; el escritorio (CubeFace) no
  lleva losa.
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
  nunca sobresale del tapete; su `Interior` copia (`lodBias: 1`) gatea
  `sceneActive` por el `detailLevel` del líder (`< 2`), no por el suyo (que
  ya incluye el `lodBias`). `tankFootprint`: disco en tambor/globo (el del
  globo encogido por `GLOBE_TANK_INSET` 0.985), engranaje 2N en plegado,
  polígono 2N en punta.
- **`Cube.wallRadius`/`wallHalfHeight`** (`wallGeometry.js`) son la única
  fuente de tamaño del interior; agua, lecho, flora, burbujas, peces, nieve y
  luces solo leen esos dos (más la banda del globo).
- **Agua Atlantis**: la ondulación corre en el vertex shader del
  `CustomMaterial` (`waveTime`, tres escalas de ola (grande/media/detalle)
  y tope de amplitud de `atlantisWater.js`: 30 % de la columna escalado y
  capado a min(8 % de la columna, 20 % del hueco hasta la tapa), con
  fábrica `AtlantisWaveAmplitude=15`); el vertex escribe `POSITION` (sin
  ello la malla no dibuja nada); la atenuación de pared va en `UV1.x`; el
  fragment modula el brillo por la pendiente y conserva el Fresnel; y
  `tickWater` solo avanza el tiempo y los dos `Texture.positionU/V`, sin
  reconstruir vértices ni normales. El borde N-gono (polígono y estrella
  plegada) subdivide cada lado en un número PAR de tramos,
  `ns = sides*m >= max(2*sides, segments)` (`rimSegments`), para resolver
  la ola corta sin mover esquinas ni contorno; el disco usa `segments`.
  Los ficheros `.vert`/`.frag` viven solo en
  `package/contents/ui/views/aquarium/shaders/` (gate store-only); no se
  depende de `QtQuick3D.Helpers` para el material.
- **Interior sin `Cube`**: `scene/cube/VolumePort.qml` es el puerto del
  sólido que consume `Interior.qml` (Cube lo alimenta y las ramas del
  interior lo reciben como `volume`); `domain/interior/fit.js` (`fitInto`)
  es el único acomodo de fuentes (fit, halfExtents, posición, rotationY y
  imageFitSize).
- **Presets**: precedencia clave a clave usuario → fábrica → manual.
  `PresetName` lee un JSON en
  `${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/<nombre>.json`
  con las 8 claves núcleo obligatorias del overlay (Shape,
  CubeFaceDisplacement, DistanceFactor, CapTop, CapBottom, Background,
  InteriorSource, Floor) y cualquier subconjunto de 17 claves extendidas
  opcionales (Transition, Fisheye, BackgroundSpin, DesktopLabels,
  DesktopLabelPosition, DesktopLabelSize, DesktopLabelOpacity, UnfoldOnOpen,
  SnowOverlay, SnowOverlayAmount, ReflectHull, WindowWobble, WindowDragMove,
  WallMode, DragInertia, WheelRotate, MultiScreen).
  `scripts/kube-preset.sh` gestiona estos archivos (list/show/save/load/delete):
  `save` guarda las 25 claves (8 núcleo + 17 extendidas) y `load` valida que
  las 8 núcleo estén presentes.
- **Calidad**: `LowQuality=false` de fábrica; la variante efectiva es
  `lowQualityEffective(requested, modelFailed)`. Un fallo de carga vuelca a
  sprite/simple un turno de bucle después (un Loader no borra su propio
  delegate), una vez por activación por subsistema, con línea `kube-effect:`.
- **Teclas de cámara**: mantener = `CAMERA_KEY_HOLD_HZ` (8) pasos/s (40°/s)
  desde la pulsación; combinan (h+k diagonal, h+l se anula, h+Arriba gira y
  hace zoom); `w`/`s` son el zoom mantenido de Arriba/Abajo y `a`/`d` el paso
  discreto de escritorio de Izquierda/Derecha; pulsación corta = un paso
  inmediato, sin animación, de `CAMERA_KEY_STEP_DEG` (5°) o
  `CAMERA_ZOOM_STEP` (0.85^pasos en el zoom). Mantener las teclas cuenta como
  giro (`turning` incluye `keyDriving`): caras y capas se atenúan y el fondo
  se oscurece como con el arrastre, y vuelven a opacas al soltar o cancelar.
- **Transparencia al girar** (`RotationTransparency`, Bool, fábrica true): OFF
  mantiene la opacidad de reposo durante el giro (caras en `FaceOpacity`,
  capas de ventana en `1`) en vez de `FaceRotationOpacity` /
  `WindowLayerRotationOpacity`; en Star las caras van al 100 % siempre (el
  contrato anti-sorting: una atenuación transparente haría que QtQuick3D
  ordene por objeto y parpadee al girar) y no les afecta. El oscurecido del
  fondo (`DimWhileRotating`) es independiente y sigue aplicando. Se resuelve
  una vez en `ScreenView` (excepción declarada en
  `check-config-owners.py`); el checkbox *Semi-transparent while rotating*
  de Apariencia deshabilita los spins de opacidad de rotación cuando está
  apagado.

Defaults de fábrica relevantes (fuente única: `main.xml`): forma Polygon;
`Background=Image` con `SkyBox` vacío → HDRI incluido;
`CubeFaceDisplacement=0`; `WindowLayerThickness=24` (0 = ventanas planas),
`WindowLayerEdgeColorOn=false`, `WindowLayerEdgeColor=#8c8c8c`,
`WindowLayerEdgeSolid=true`;
`Floor=true` con `FloorOpacity=0` (espejo
puro); `WindowLayering=false`, `WindowLayerDeform=true`,
`WindowLayerPlateOpacity=0`; `FaceOpacity=1`,
`FaceRotationOpacity`/`WindowLayerRotationOpacity=0.3`,
`RotationTransparency=true`;
`CapTopOpacity`/`CapBottomOpacity=60`; `InteriorSpin=false`,
`InteriorSource=Atlantis`, `ModelExample=Fox`, `ModelScale=0.8`,
`AtlantisFishCount=7`, `AtlantisFishSize=9`, `AtlantisFishSpeed=1.0`,
`AtlantisWaveAmplitude=15`, `AtlantisWaveSpeed=0.65`;
`Transition=Glide`; `Fisheye=false` (gran angular por cámara, no barrel);
`BackgroundSpin=0.15`; `DesktopLabels=true` (Position Top, Size 100, Opacity
100); `UnfoldOnOpen=false`; `SnowOverlay=false` (Amount 120);
`ReflectHull=false`; `WindowWobble=false`; `WindowDragMove=false`;
`WallMode=false`; `DragInertia=true`; `WheelRotate=false`;
`MultiScreen=false`; `GesturesOn=false`.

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
| Izquierda / Derecha o a / d | escritorio anterior / siguiente (cicla caras reales; para en los bordes de una forma limitada) |
| Arriba / Abajo o w / s | zoom acercar / alejar (dentro de minRadius/maxRadius; w/s son el zoom mantenido de Arriba/Abajo) |
| E | expo (grid de escritorios) |
| O | scale (overview de ventanas) |
| Tab / Shift+Tab | escritorio anterior / siguiente (cicla caras; en expo/scale cicla el foco del grid) |
| Home / End | primer / último escritorio |
| 1..9 | salto directo al escritorio N (ignorado si no existe) |
| Intro / Espacio | centrar en el escritorio seleccionado |
| Esc | cerrar |

Ratón y gestos: rueda = zoom (o una cara/escritorio por notch si
`WheelRotate`); pan con botón medio; Ctrl+arrastrar mueve la ventana al
escritorio destino si `WindowDragMove`; gestos globales de 3 dedos si
`GesturesOn` (swipe Izquierda/Derecha cambia de escritorio o gira una cara
con el cubo abierto, Arriba/Abajo abre/cierra el cubo, pinch hace zoom);
edge-flip/hot-corners según `EdgeAction`+`EdgeSide`. En `WallMode` (grid 2D),
pan/flechas mueven la selección y Enter/Espacio cambia el escritorio en vivo.

h/l/j/k y Arriba/Abajo son estado mantenido, no pulsaciones:
`Keys.onPressed/onReleased` marcan el eje en `setKeyHeld` (ignorando
`isAutoRepeat`); un `FrameAnimation` llama a `keyTick()` mientras haya
eje pulsado y `effect.activated`. Una pulsación corta aplica **un paso
inmediato** (5° en giro/inclinación, un paso de zoom en Arriba/Abajo), sin
animación; mantener la tecla sigue a `CAMERA_KEY_HOLD_HZ` pasos por segundo
(8, 40°/s) desde ese mismo instante, con `dt` leído del reloj
(`lastKeyMs`) y acotado por `CAMERA_KEY_HOLD_DT_MAX`. Izquierda/Derecha son
pasos discretos (`Keys.onLeftPressed`/`onRightPressed`). El estado se limpia
al soltar, al cerrar el efecto, al perder el foco y al destruir el
controlador.

## Pitfalls

- **Error JS en un cuerpo QML congela la escena en silencio** (QML registra y
  sigue): gate `hunt-free-vars.py` + journal del anidado.
- **`Keys.on<Letra>Pressed` no existe**: el adjunto `Keys` no tiene señal
  por letra; un `onJPressed` deja el efecto sin cargar. Gate
  `check-qml-keys.py`.
- **Un vertex shader propio que no escribe `POSITION` no dibuja nada**:
  Qt no avisa; un `CustomMaterial` sustituye el pipeline vertex por defecto.
  Gate `check-shaders.py`.
- **KWin cachea el QML por proceso compositor**: reiniciar KWin, no recargar.
- **Reinstalar no carga el efecto**: `qdbus6 org.kde.KWin /Effects
  org.kde.kwin.Effects.loadEffect kube-effect` + `isEffectLoaded`.
- **assimp opcional**: sin él Qt rechaza todo .glb. `pacman -S assimp` /
  `dnf install assimp` / `apt install libassimp5` / `zypper install
  libassimp6`.
- **glTF de terceros**: meshopt, KTX2 y rotaciones normalizadas no los lee
  `gltfAnimation.js` (solo float32): re-decodificar antes de incluir.
- **XHR file://**: modelos de usuario y presets necesitan
  `QML_XHR_ALLOW_FILE_READ=1`; el instalador ya crea
  `~/.config/environment.d/kube-effect.conf` (solo hace falta re-login si se
  instaló desde Tienda, que no lo crea); los incluidos no lo necesitan (viajan
  en `modelBytes.js` + chunks).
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
