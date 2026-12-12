# AGENTS.md — kube-effect

Efecto de escritorio para KWin (cubo de escritorios) en QML puro con
QtQuick3D. Id `kube-effect`. El artefacto es `package/`
(KPackage type `KWin/Effect`). Solo Wayland. Docs en español; código y
comentarios en inglés; `config.ui` en inglés con traducciones en `po/`.
Un cambio por vez, verificado antes del siguiente.

## Reglas

- Solo QML/JS en `package/` más los assets binarios de
  `contents/backgrounds/` y `contents/examples/`.
- Un `Repeater3D` con modelo inestable recrea cada delegate: la escena se
  instancia una sola vez (modelo estable, p. ej. `fishState.length`) y la
  aparición progresiva es un Timer por delegate que cambia `modelFile`.
  El reloj del acuario solo corre con el efecto visible (`sceneActive`).
- **Solo Wayland**; nada de rutas X11.
- Las pruebas visuales las hace el usuario (sesión propia o el arnés
  anidado). El agente no saca capturas salvo pedido explícito.
- Antes de implementar, acordar alcance; al terminar, `scripts/verify.sh`
  en verde y el gate Sonar OK.
- Comentarios en inglés, cortos (1-3 líneas), solo contrato presente: sin
  narrar el pasado, sin referenciar código muerto, sin números de bug.
- Sin commit sin verificación visual del usuario cuando cambie el render.

## Repo

- `package/metadata.json` — `KPackageStructure=KWin/Effect`,
  `X-Plasma-API=declarativescript`, `X-KDE-ConfigModule=kcm_kwin4_genericscripted`,
  `X-KWin-Config-TranslationDomain=kwin_effect_kube_effect`.
  `KPlugin.Version` es la fuente del `versionLabel` del KCM.
- `contents/config/main.xml` — esquema KConfigXT (los conteos los imprime
  `check-schema.py`).
- `contents/ui/config.ui` — KCM genérico: un widget `kcfg_*` por entry,
  6 pestañas (General, Background, Appearance, Windows, Interior,
  Advanced), dependencias de switches ocultas con `<connections>`, sin
  lógica propia.
- `contents/locale/<lang>/LC_MESSAGES/*.mo` — generados, 6 idiomas.
- `contents/backgrounds/` — HDRI `default-360.exr` (fondo de fábrica, Poly
  Haven CC0; `.jpg` es solo preview), `snow-01.jpg`, `snow-flake.png`,
  `sand-composite.jpg`, `water-surface.png`, `water-sparkle.png`, sprites
  `fish-1..3.png`.
- `contents/examples/` — modelos: 3 ejemplos del KCM (`ModelExample`:
  melatonina RDKit, clownfish Vinish CC BY 4.0, fox Khronos CC BY 4.0;
  default Fox), el pool de 9 peces Atlantis (`FISH_POOL` en
  `atlantisConstants.js`; Vuena/tevy CC0, Vinish CC BY 4.0), flora estática
  (grass/rock/coral), `bubble-1.png` y los props navideños de `xmas/`.
  Los tevy/vuena van re-decodificados: sin meshopt, texturas PNG ≤512,
  rotaciones float32, LOD1 eliminado (Qt pinta todos los nodos).
  `scripts/gen-model-bytes.py` vuelca los clips a `modelBytes.js` (base64).

### `contents/ui/` — escena

Estructura (sin duplicados; una sola copia por archivo):
`main.qml` (raíz, único entry point de KWin) + `modelBytes.js` (generado),
`domain/` (JS puro por feature: `aquarium/` —`atlantisSwim.js` fachada sobre
`atlantisSwimState/Rest/World.js`, `atlantisBehavior/Constants/Flora/Substrate/
Water.js`, `atlantisBubbles.js`, `atlantisVolume.js`, `atlantisGeometry.js`
(solo `wallDistance`)—; `christmas/`; `interior/`; `windowlayers/edges.js`;
`common/scalars.js`, `common/geometry/{layerGeometry,hullGeometry}.js`,
`common/constants/{helpers,background,camera,cylinder,caps,interior,floor,
sources}.js` con `core.js` como fachada `Constants.*`),
`scene/` (nodos/controles QML: `camera/`, `cube/`, `background/`, `floor/`,
`windowlayers/`, `debug/`, `model/` —`InteriorModel.qml`, compartido—) y
`views/` (composición por feature: `aquarium/` —`Aquarium.qml` +
`AquariumSchoolFish.qml` (delegate) + `AquariumMirror.qml` (reflejo)—, `christmas/`
—`ChristmasScene.qml` + `ChristmasProp.qml` (delegate) +
`ChristmasMaterials.qml` (paleta low-quality) + `Snowfall.qml` +
`ChristmasLights.qml`—, `interior/` —`Interior.qml` (controller) +
`InteriorModelBranch.qml` (holder .glb + torus) + `InteriorImageBranch.qml`
(card + probe + textura) + `InteriorMaterials.qml` (tint + mirror fade) +
`InteriorTorus.qml`—). Dirección de dependencias:
`views → scene/model`, `scene → views/interior` solo vía `Cube`/`FloorMirror`
(al interior como propiedad/tipo); `domain` no importa QML de escena.
Los imports QML entre carpetas son por directorio (`import "../cube"`); los JS,
por fichero. Las rutas de assets (`Qt.resolvedUrl`, `Loader.source`) se
resuelven desde la carpeta del QML que las declara.

- `main.qml` — SceneEffect raíz; UN `ShortcutHandler` (`Meta+C`,
  reasignable). `Meta+Shift+C` es solo el atajo del arnés anidado.
- `Cube.qml` / `CubeFace.qml` / `CapsPair.qml` / `Cap*.qml` — sólido
  N-gono/cilindro con huecos de ventana, capas de cara y tapas.
- `ScreenView.qml` / `DesktopView.qml` / `CubeCameraController.qml` —
  vista por pantalla/escritorio y cámara. `ScreenCube.qml` (`scene/camera/`,
  raíz `Cube`) concentra el wiring estático (RAW kcfg + resolvers);
  `ScreenView` solo alimenta bindings vivos (pose, gate, LOD, opacidades).
  El sampler de spin no corre en outputs que no dibujan y salta en idle.
- `HullBackground.qml` (+`HullGradient/Radial/Video.qml`) — fondo del
  casco: color/gradiente/imagen/vídeo, degrada con Loader.
- `Interior.qml` (`views/interior/`, controller) — objeto interior; una sola fuente
  activa (`InteriorSource`); los gates de volumen Atlantis (`atlantisVolumeOk`:
  `faceCount >= 3 && !isSheet`) también aplican a Christmas. Conserva TODAS
  las props (contrato de aliases con `Cube.qml`); las ramas son vistas
  tontas con inputs resueltos. Reintenta el warn de volumen con
  `Connections` a `solid.faceCount` (el modelo asienta tras el check).
- `InteriorModel.qml` (`scene/model/`, compartido) — .glb/.gltf/.obj (único import de AssetUtils, tras
  Loader). Player de clips propio: `clipName` por nombre (nunca cae al
  índice 0), `motionGain`, `playback` (pose estática), `mirrorCopy`. Los
  modelos incluidos leen `modelBytes.js`; solo un archivo del usuario pasa
  por XMLHttpRequest. Secciones MVC con banners (inputs, clips, parse,
  bounds, load, read, pairing, materiales, playback, nodos).
- `Aquarium.qml` (+`atlantis*.js`) — cardumen Boids de `InteriorModel`
  animado; espejo sigue los transforms del líder (una sola simulación).
  Contención con extents reales post-fit; la huella horizontal es el
  círculo inscrito (las esquinas entre caras dejan costura); el empuje de
  pared usa ese mismo círculo, o el pez queda pegado al cristal.
  `disturbance` (giro rápido) escala crucero, dispara saltos y oleaje.
  `AquariumMirror.qml` (reflejo: `school` + `leader`) y
  `AquariumSchoolFish.qml` (delegate: `school`) reciben el objeto entero,
  el patrón que `Aquarium` ya usa con `solid`. Texturas con
  `source: cond ? url : ""` (agua/arena solo si su flag).
- `ChristmasScene.qml` (+`christmas*.js`, `Snowfall.qml`,
  `ChristmasLights.qml`, `lights.js`) — bola de nieve; guirnaldas entre
  esquinas adyacentes; pool fijo de billboardes; todo estático salvo el
  reloj del acuario. `ChristmasProp.qml` (delegate: `globe`) y
  `ChristmasMaterials.qml` (paleta, un `fade`). `tickLights` no corre
  con luces apagadas; texturas con gate (`groundOn`, `snow.active`).
- `AtlantisBubbles.qml` / `AtlantisFlora.qml` / `AtlantisWater*.qml` /
  `AtlantisSeabed.qml` — burbujas (pool fijo de 12), flora seeded estática
  y láminas de agua/suelo sobre el mesh de tapa (`capGeometry.js`).
- `Floor.qml` / `FloorMirror.qml` — tapete y reflejo geométrico (copia
  volteada, fade por material Blend propio). El espejo del acuario invierte
  el culling (`BackFace`↔`FrontFace`: la escala negativa invierte el
  winding) y corre un LOD más grueso (`lodBias: 1`).
- `WindowLayers.qml` / `LayerQuad.qml` (`scene/windowlayers/`), `edges.js` (`domain/windowlayers/`) / `layerGeometry.js` (`domain/common/geometry/`) —
  capas 3D planas opcionales por ventana; parser de bordes KCM 1..8 →
  enum KWin 0-based.
- `domain/common/constants/core.js` — fachada `Constants.*`; enums y escalares viven en los módulos por sección de `domain/common/constants/`; `DEFAULT_*` = defaults NO-enum del
  esquema. `arcGeometry.js`, `capGeometry.js`, `gltfAnimation.js`,
  `interiorGeometry.js`, `modelBytes.js` (generado) son JS puro sin KWin.
- `DebugHud.qml`, `SpinNode.qml`, `VideoDome.qml`, `InteriorTorus.qml`.

## Contratos (los valida `scripts/check-schema.py`)

- Cada entry tiene exactamente un widget `kcfg_*` y viceversa; la clase de
  widget casa con el tipo del entry; cada entry vive en un `<group>`.
- Los módulos de `domain/common/constants/` (vía la fachada `core.js`) reflejan `main.xml`: mismos nombres de enum, orden e
  índices 0..n-1. Defaults Enum válidos entre sus choices.
- Los combos Enum listan choices en orden; cada combo que maneja un
  QStackedWidget tiene una página por choice y la página i menciona el
  choice i; `<connections>` referencian widgets existentes.
- Defaults NO-enum: el valor del esquema debe coincidir con la constante
  `DEFAULT_<ENTRY>` / `<ENTRY>_DEFAULT` del módulo que lo define en `domain/common/constants/` (alias en
  `DEFAULT_CONSTANT_ALIASES`). Si la constante no existe, la entrada no se
  valida: no borrar `DEFAULT_*` en uso.
- `versionLabel` == `"kube-effect "` + `KPlugin.Version`.
- Tapas: cada lado se configura SOLO con sus claves `CapTop*`/`CapBottom*`;
  las tablas por lado comparten nombres/orden/índices, así un solo juego
  de resolvers alimenta ambos lados.
- `ModelClip` Int 0..99, índice 0-based; solo .glb anima. `ModelExample`
  (default Fox) override de archivo; None devuelve el control a
  `ModelFile`. `InteriorObject`: Off=0/Torus=1 (remapeo libre: proyecto sin
  publicar; la regla append-last protege kwinrc publicados).
- Defaults de fábrica: `Floor=true` con `FloorOpacity=0` (espejo puro),
  `Background=Image` con `SkyBox` vacío → HDRI incluido,
  `CubeFaceDisplacement=10`, `WindowLayering=false`, `FaceOpacity=1`,
  `FaceRotationOpacity`/`WindowLayerRotationOpacity=0.3`,
  `InteriorSpin=false`, `LowQuality=true` (peces sprite; la flora sigue leyendo .glb y necesita assimp),
  `InteriorSource=Atlantis`, `ModelExample=Fox`, `ModelScale=0.8`,
  `AtlantisFishCount=7`, `AtlantisFishSize=9`, `AtlantisFishSpeed=1.0`,
  `attack: ""` en todas las especies (evento de proximidad implementado y
  apagado). El gate de volumen deja el interior vacío con 1-2 escritorios.

## Verificación

`scripts/verify.sh` (exit 0 = verde; `--fix` aplica qmlformat):

1. qmllint — errores fuera; warnings solo en
   `ALLOWED='import unused-imports id-shadows-member property-override unresolved-type'`.
   `unqualified` y `missing-property` NO se admiten: el ruido de runtime se
   silencia con `qmllint disable` en el sitio, nunca ampliando ALLOWED.
   Corre con `-I tools/kwin-stub` (stub de lint de `org.kde.kwin`; no viaja
   en `package/`).
2. qmlformat (IndentWidth=2, `.qmlformat.ini`).
3. xmllint `config.ui`/`main.xml`; 4. JSON de `metadata.json`;
   5. `check-schema.py` (contratos de arriba; requiere Python 3.11+);
   5b. `hunt-free-vars.py` — variables libres y TDZ en cuerpos JS de QML
   (qmllint no modela el ámbito local; una ReferenceError congela la escena
   en silencio);
   6. `bash -n kwin-nested-test.sh`;
   7. store-only: `package/` solo QML/JS/XML/UI/JSON + `.mo` + assets
   binarios declarados; 7b/7c exigen el panorama y cada ruta de
   `EXAMPLE_PATHS`/`FISH_POOL`/`GRASS_PATHS`/`ROCK_PATHS`/`CORAL_PATHS`/
   `CHRISTMAS_PROPS`;
   8. `qmltestrunner -input tests/ -import /usr/lib/qt6/qml`;
   9. i18n: 6 `.mo` al día, `msgfmt --check`, 0 fuzzy/untranslated y
   `msgcmp` contra un pot fresco;
   9b. `modelBytes.js` al día (si cambia un .glb, regenerar);
   10. `reuse lint` (anotaciones en `REUSE.toml`).

Rutas Qt: `QT6_BIN` (default `/usr/lib/qt6/bin`), `QML_IMPORT`
(default `/usr/lib/qt6/qml`).

**Alcance real de la suite:** `tests/tst_*.qml` solo ejercita la lógica
pura (Boids, contención, soak de 60 s, arcos/tapas, glTF, fit, bordes,
defaults y resolvers); NO ejecuta componentes QML ni el API de KWin. El
verde de la suite no sustituye `hunt-free-vars.py` ni la prueba en el
anidado; los journal del compositor son la fuente de verdad para
ReferenceError/TypeError.

Formas ya vistas de romper la escena con suite verde: extraer un componente
deja colgando una ref cruzada (`Cube` leía `modelLoaderItem` tras moverlo:
alias de compat en el dueño + revisión cruzada de bindings `item.*` contra
props del destino); `QtObject` inline borra tipos para qmllint
(`missing-property` en cada uso: agrupar con componentes tipados, no con
`QtObject`); `hunt-free-vars.py` no cubre cuerpos de handlers QML
(`onLoaded:`/`onStatusChanged:`: el owner-scope no está modelado, revisar
a mano); identificador libre
o TDZ en un cuerpo QML (guarda `hunt-free-vars.py` + journal), fallback de
extents mal asumido y defaults de tamaño/enum desalineados (guarda tests +
captura del anidado).

## Arnés anidado

`scripts/kwin-nested-test.sh`: KWin anidado 1600x900 como instalación
limpia (kwinrc de fábrica, 3 escritorios — el mínimo del acuario —, apps
por cara, plasmashell, D-Bus/XDG aislados en `${TMPDIR:-/tmp}`). Meta+C no
llega (el host se lo queda): usa `Meta+Shift+C`
(`KUBE_NESTED_SHORTCUT`). Env: `KUBE_NESTED_DESKTOPS`,
`KUBE_NESTED_CONFIG=clean|host`, `KUBE_NESTED_INHERIT_EFFECT_SECTION=1`,
`KUBE_NESTED_WALLPAPER`, `KUBE_NESTED_APPS`, `KUBE_NESTED_LOG_RULES`,
`KUBE_NESTED_WAYLAND_DEBUG=1`, `KUBE_NESTED_IMPORT_TRACE=1`,
`KUBE_NESTED_KEEP_EFFECTS`, `KUBE_NESTED_OUTPUTS` (salidas extra, def. 1).
Flags: `--no-plasma`, `--no-apps`, `--all`, `--with-plasma`,
`--no-test-wallpaper`, `--no-follow`, `--help`. No toma
capturas. Journal: `journalctl --user
_PID=$(cat `${TMPDIR:-/tmp}`/kube-effect-nested-$UID/nested.pid)`.

## i18n

Fuente inglés (`config.ui` + `i18nd/i18ndc` en QML), dominio
`kwin_effect_kube_effect`, 6 idiomas: es fr zh_CN ja de pt_BR.

```sh
python3 scripts/i18n.py extract   # po/messages.pot
python3 scripts/i18n.py build     # po/*.po → .mo (msgfmt --check)
```

Flujo: editar strings → extract → msgmerge sobre `po/*.po` → build →
`verify.sh`. Los `.mo` nunca se editan a mano.

## Sonar

Gate local en `http://localhost:9000` (instancia compartida),
`sonar-project.properties` con `sonar.sources=package,scripts` y
`sonar.text.inclusions`.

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
`verify.sh`; `release.yml` (push a main) verify → build → release con el
tarball.

## Licencia

Código, docs, capturas y texturas procedurales: CC0-1.0 (Cesar Guzman).
Los archivos derivados del ejemplo QML de KDE conservan el copyright de
Vlad Zahorodnii bajo CC0-1.0. Assets externos: CC0-1.0 o CC BY 4.0, con
atribución en `REUSE.toml`, `docs/ATTRIBUTIONS.md` y los README;
`metadata.json` declara `CC0-1.0 AND CC-BY-4.0`.

## Pitfalls

- **Error JS en un cuerpo QML congela la escena en silencio** (QML registra
  y sigue): gate estático `hunt-free-vars.py` + journal del anidado.
- **KWin cachea el QML por proceso compositor**: tras cambiar QML,
  reiniciar KWin; recargar el efecto no basta (bug #514131).
- **Reinstalar el paquete no carga el efecto**: `qdbus6 org.kde.KWin
  /Effects org.kde.kwin.Effects.loadEffect kube-effect` y confirmar con
  `isEffectLoaded`.
- **assimp es opcional en qt6-quick3d y sin él Qt rechaza todo .glb**:
  `pacman -S assimp` / `dnf install assimp` / `apt install libassimp5` /
  `zypper install libassimp5`. `InteriorModel` nombra la causa en journal.
- **Degradación**: ProceduralMesh exige Qt 6.6+; preset Torus Qt 6.9+ con
  fallback #Cube; APIs per-screen de KWin 6.7+ (fallback en 6.5-6.6).
- **XHR file://**: los modelos del usuario necesitan
  `QML_XHR_ALLOW_FILE_READ=1` en el entorno de KWin
  (`~/.config/environment.d/kube-effect.conf` + re-login); los incluidos
  no (viajan en `modelBytes.js`). El KCM muestra el comando.
- **RuntimeLoader puede dar Success antes de conectar el `Connections`**:
  `InteriorModel` llama `runReady()` también desde `Component.onCompleted`.
- **glTF de terceros**: meshopt, KTX2 y rotaciones normalizadas no los lee
  `gltfAnimation.js` (solo float32): re-decodificar antes de incluir.
- **Tick del nado**: reloj único de `Interior` (16 ms con ≤7 peces, 33 ms
  con más; Boids cada 2 ticks con >12). Solo líder, efecto visible y
  pantalla dibujada.
- **Requisitos**: Plasma 6.5+ / Qt 6.9 (6.7+ recomendado por las APIs
  per-screen), `qt6-quick3d`. Sin restricción por GPU.
