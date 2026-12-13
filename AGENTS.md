# AGENTS.md: kube-effect

Efecto de escritorio para KWin (cubo de escritorios) en QML puro con
QtQuick3D. Id `kube-effect`. El artefacto es `package/`
(KPackage type `KWin/Effect`). Docs en español; código y comentarios en
inglés; `config.ui` en inglés con traducciones en `po/`.

## Reglas

- Solo QML/JS en `package/` más los assets binarios de
  `contents/backgrounds/` y `contents/examples/`; solo Wayland.
- Un modelo inestable en el `Repeater3D` recrea cada delegate: usar uno
  estable (p. ej. `fishState.length`). La aparición progresiva es un Timer
  por delegate que cambia `modelFile`. El reloj del acuario solo corre con
  `sceneActive`.
- **Los escritorios nunca se cruzan**: el plegado invertido comparte solo la
  arista con su vecino y el plegado por punta solo el vértice interior, cada
  panel con su sector; `tests/tst_starCrossing.qml` es el gate. El gap de
  `CubeFaceDisplacement` es separación real en toda forma y los negativos
  valen 0 salvo en el polígono (que solapa): así el invariante vale siempre.
- Las pruebas visuales las hace el usuario (sesión propia o arnés anidado);
  sin capturas salvo pedido explícito. Sin commit sin esa verificación
  cuando cambie el render.
- Antes de implementar, acordar alcance; al terminar, `scripts/verify.sh`
  en verde y el gate Sonar OK. Comentarios cortos (1-3 líneas), sobre el
  contrato presente.

## Repo

- `package/metadata.json`: `KPackageStructure=KWin/Effect`,
  `X-Plasma-API=declarativescript`, `X-KDE-ConfigModule=kcm_kwin4_genericscripted`,
  `X-KWin-Config-TranslationDomain=kwin_effect_kube_effect`.
  `KPlugin.Version` es la fuente del `versionLabel` del KCM.
- `contents/config/main.xml`: esquema KConfigXT.
- `contents/ui/config.ui`: KCM genérico: un widget `kcfg_*` por entry,
  6 pestañas (General, Background, Appearance, Windows, Interior,
  Advanced), dependencias entre switches con `<connections>`, sin
  lógica propia. Lleva stacks por choice: `shapeStack` (indexado por
  `Shape`: Polygon, Cylinder, Globe, Star), `bgModeStack`,
  `bgPictureStack`, `capTopStack`, `capBottomStack`, `interiorStack` y
  `modelSourceStack`. Las opciones que lee una sola forma viven solo en la
  página de esa forma (`shapeStack`: `GlobeCapShare` en Globe,
  `StarPointDepth` en Star). El grupo de mapeo/ajuste/rotación del fondo
  vive en la página Image de `bgModeStack`; la página Video apunta a él.
- `contents/locale/<lang>/LC_MESSAGES/*.mo`: generados, 6 idiomas.
- `contents/backgrounds/`: HDRI `default-360.exr` (fondo de fábrica, Poly
  Haven CC0; `.jpg` es solo preview), `snow-01.jpg`, `snow-flake.png`,
  `sand-composite.jpg`, `water-surface.png`, `water-sparkle.png`, sprites
  `fish-1..3.png`.
- `contents/examples/`: modelos: 3 ejemplos del KCM (`ModelExample`:
  melatonina RDKit, clownfish Vinish CC BY 4.0, fox Khronos CC BY 4.0;
  default Fox), el pool de 9 peces Atlantis (`FISH_POOL` en
  `atlantisConstants.js`; Vuena/tevy CC0, Vinish CC BY 4.0), flora estática
  (grass/rock/coral), `bubble-1.png` y los props navideños de `xmas/`.
  Los tevy/vuena van re-decodificados: sin meshopt, texturas PNG ≤512,
  rotaciones float32, sin LOD1 (Qt pinta todos los nodos).
  `scripts/gen-model-bytes.py` vuelca los clips a `modelBytes.js` (base64).

### `contents/ui/`: escena

Estructura (sin duplicados; una sola copia por archivo):
`main.qml` (raíz, único entry point de KWin) + `modelBytes.js` (generado),
`domain/` (JS puro por feature: `aquarium/` (`atlantisSwim.js` fachada sobre
`atlantisSwimState/Rest/World.js`, `atlantisBehavior/Constants/Flora/Substrate/
Water.js`, `atlantisBubbles.js`, `atlantisVolume.js`); `christmas/`;
`interior/` (geometría y colocación: arcos, tapas, globo y
`starGeometry.js` con plegado invertido y plegado por punta);
`common/{scalars,rng}.js`,
`common/geometry/{layerGeometry,hullGeometry,wallGeometry,floorGeometry,
capPlan}.js` (`capPlan.js` resuelve forma→tapa y `shapeFootprint` forma→suelo
contra las mallas ACTIVAS; `tankFootprint` añade el suelo del tanque: el
mismo contorno, con el disco de banda del globo),
`common/constants/{helpers,background,camera,cylinder,caps,interior,floor,
presets,sources}.js` con `core.js` como fachada `Constants.*`),
`scene/` (nodos/controles QML: `camera/`, `cube/`, `background/`, `floor/`,
`windowlayers/`, `debug/`, `model/` (`InteriorModel.qml`, compartido)) y
`views/` (composición por feature: `aquarium/` (`Aquarium.qml` +
`AquariumSchoolFish.qml` (delegate) + `AquariumMirror.qml` (reflejo)), `christmas/`
(`ChristmasScene.qml` + `ChristmasProp.qml` (delegate) +
`ChristmasMaterials.qml` (paleta low-quality) + `Snowfall.qml` +
`ChristmasLights.qml`), `interior/` (`Interior.qml` (controller) +
`InteriorModelBranch.qml` (holder .glb + torus) + `InteriorImageBranch.qml`
(card + probe + textura) + `InteriorMaterials.qml` (tint + mirror fade) +
`InteriorTorus.qml`)). Dirección de dependencias:
`views → scene/model`, `scene → views/interior` solo vía `Cube`/`FloorMirror`
(al interior como propiedad/tipo); `domain` no importa QML de escena.
Los imports QML entre carpetas son por directorio (`import "../cube"`); los JS,
por fichero. Las rutas de assets (`Qt.resolvedUrl`, `Loader.source`) se
resuelven desde la carpeta del QML que las declara.

- `main.qml`: SceneEffect raíz; un solo `ShortcutHandler` (`Meta+C`,
  reasignable).
- `Cube.qml` / `CubeFace.qml` / `CapsPair.qml` / `Cap*.qml` /
  `Star*Mesh.qml`: sólido N-gono/cilindro con huecos de ventana, capas de
  cara y tapas; el panel plegado de la estrella.
- `ScreenView.qml` / `DesktopView.qml` / `CubeCameraController.qml`:
  vista por pantalla/escritorio y cámara. `ScreenCube.qml` (`scene/camera/`,
  raíz `Cube`) concentra el wiring estático (RAW kcfg + resolvers);
  `ScreenView` solo alimenta bindings vivos (pose, gate, LOD, opacidades).
  El sampler de spin no corre en outputs que no dibujan y salta en idle.
  Teclas: `h`/`l`/`j`/`k` empujan la vista `CAMERA_KEY_STEP_DEG` (5°) sobre
  el rango de giro de la forma, sin saltar a la cara siguiente; Izq/Der dan el
  paso de escritorio, Arriba/Abajo hacen zoom (`CAMERA_ZOOM_STEP`) dentro de
  `minRadius`/`maxRadius`; Intro/Espacio centra y Esc cierra.
- `HullBackground.qml` (+`HullGradient/Radial/Video.qml`): fondo del
  casco: color/gradiente/imagen/vídeo, degrada con Loader.
- `Interior.qml` (`views/interior/`, controller): objeto interior con una
  sola fuente activa (`InteriorSource`). El gate de volumen
  (`atlantisVolumeOk(Cube.volumeClosed)`) vale para Atlantis y Christmas: con
  1-2 escritorios la hoja plana y Star no pintan nada. Conserva todas las
  props (aliases con `Cube.qml`); las ramas son vistas tontas con inputs
  resueltos. El warn de volumen reintenta al asentar el modelo
  (`solid.faceCount`).
- `InteriorModel.qml` (`scene/model/`, compartido): .glb/.gltf/.obj (único
  import de AssetUtils, tras Loader). Player de clips propio: `clipName` por
  nombre (nunca cae al índice 0), `motionGain`, `playback` (pose estática),
  `mirrorCopy`. Los modelos incluidos leen `modelBytes.js`; solo un archivo
  del usuario pasa por XMLHttpRequest.
- `Aquarium.qml` (+`atlantis*.js`): cardumen Boids de `InteriorModel`
  animado; espejo sigue los transforms del líder (una sola simulación).
  Contención con extents reales post-fit; la huella horizontal es el
  círculo inscrito (las esquinas entre caras dejan costura); el empuje de
  pared usa ese mismo círculo, o el pez queda pegado al cristal.
  `disturbance` (giro rápido) escala crucero, dispara saltos y oleaje.
  `AquariumMirror.qml` (reflejo: `school` + `leader`) y
  `AquariumSchoolFish.qml` (delegate: `school`) reciben el objeto entero.
  Texturas con `source: cond ? url : ""` (agua/arena solo si su flag).
- `ChristmasScene.qml` (+`christmas*.js`, `Snowfall.qml`,
  `ChristmasLights.qml`, `lights.js`): bola de nieve; guirnaldas entre
  esquinas adyacentes (en cualquiera de las dos estrellas, entre vértices del
  mismo contorno 2N del suelo); pool fijo de billboardes; todo estático salvo
  el reloj del acuario. `ChristmasProp.qml` (delegate: `globe`) y
  `ChristmasMaterials.qml` (paleta, un `fade`). `tickLights` no corre
  con luces apagadas; texturas con gate (`groundOn`, `snow.active`).
- `AtlantisBubbles.qml` / `AtlantisFlora.qml` / `AtlantisWater*.qml` /
  `AtlantisSeabed.qml`: burbujas (pool fijo de 12), flora seeded estática
  y láminas de agua/suelo sobre el mesh de tapa (`capGeometry.js`). La
  arena (y el suelo de nieve) usa `Cube.tankShape` (`tankFootprint`): en
  el layout por punta es el polígono 2N de la tapa; en el plegado sigue siendo
  el engranaje 2N (junta + pliegue, fase 1: no incorpora la esquina del panel,
  así que con gap alcanza el vértice del anillo y tapa la boca de la rendija
  a ras de suelo), en tambor/globo un disco (el del globo es el de la banda,
  encogido por `GLOBE_TANK_INSET` 0.985 para que su borde plano nunca cruce la
  malla teselada) y en polígono el N-gono interior del muro. `atlantisSubstrate.js` genera la
  estrella como abanico radial del polígono 2N (anillo exterior = el contorno
  exacto, ningún triángulo fuera de la huella); las guirnaldas leen el mismo
  `tankShape.star`.
- `Floor.qml` / `FloorMirror.qml`: tapete y reflejo geométrico (copia
  volteada, fade por material Blend propio). El espejo del acuario invierte
  el culling (`BackFace`↔`FrontFace`: la escala negativa invierte el
  winding) y corre un LOD más grueso (`lodBias: 1`). Plano y huella salen de
  `floorGeometry.js`; las tapas reflejadas son la misma malla real
  (`activeCapMesh`, globo incluido) para que el reflejo no desborde el
  tapete.
- `WindowLayers.qml` / `LayerQuad.qml` / `LayerQuadMesh.qml`
  (`scene/windowlayers/`) / `layerGeometry.js` (`domain/common/geometry/`):
  capas 3D opcionales por ventana. `WindowLayerDeform` (Bool, fábrica ON)
  escoge la geometría por forma: globo y tambor = parche de superficie
  subdividido (`globeLayerPatch` / `cylinderLayerPatch` sobre
  `globeLayerPlacement`: longitud px/R y latitud py/H·2·halfSpan en la bola
  (el gap vive en R, la luna mide W), longitud px/R en el arco; normales
  radiales, rect recortado a
  la cara, UV relativas a la ventana); estrella (ambos layouts) = quad
  partido en el pliegue, cada mitad plana sobre su lado del panel
  (`starLayerPatch` / `starLayerSurface`, UV 0..0.5 / 0.5..1, misma arista
  de pliegue); OFF deja cualquier forma en el plano tangente al centro de la
  cara (`planeLayerPlacement`). Presupuesto del parche: columnas =
  ceil(anchoPx/120) (1..16), filas = ceil(altoPx/240) (1..8), una
  `ProceduralMesh` por ventana (`LayerQuadMesh.qml`, Helpers aislado tras
  Loader; si el módulo falta cae al quad plano y avisa una vez por cara) que
  solo se reconstruye al cambiar rect/cara/radio/span, nunca por frame; el
  suelo espeja la misma malla. La profundidad del stack se suma como
  traslación del parche en la normal exterior de su centro (radial en
  bola/tambor, +Z en la estrella), así las capas ordenan y no se cruzan.
  Culling, material, LOD y opacidad no cambian. El velo/plato (`z=-2`) queda
  apagado en toda cara curva o plegada (globo, tambor y estrella) y solo pinta
  en una cara plana.
- `domain/common/constants/core.js`: fachada `Constants.*`; enums y
  escalares viven en los módulos por sección. `arcGeometry.js`,
  `capGeometry.js`, `gltfAnimation.js`, `interiorGeometry.js` y
  `modelBytes.js` (generado) son JS puro sin KWin.
- `DebugHud.qml`, `SpinNode.qml`, `VideoDome.qml`, `InteriorTorus.qml`.

## Contratos (los valida `scripts/check-schema.py`)

- Cada entry tiene exactamente un widget `kcfg_*` y viceversa; la clase de
  widget casa con el tipo del entry; cada entry vive en un `<group>`.
- Un widget `kcfg_*` cuelga de una sola página: un control condicionado por
  un enum va en la página del stack de ese enum, nunca duplicado.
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
- Tapas: cada lado se configura solo con sus claves `CapTop*`/`CapBottom*`;
  las tablas por lado comparten nombres/orden/índices y un solo juego de
  resolvers alimenta ambos lados.
  No hay casquetes con aspecto ni switch propios: cada lado se pinta mientras
  su switch (CapTop el norte, CapBottom el sur) está encendido, con el
  contenido/color/gradiente/imagen/ajuste/opacidad de su lado aplicado sobre
  la superficie de cierre (tapa N-gono, disco del tambor, engranaje 4N del
  plegado con gap o casquete esférico, con las UV de esa superficie: planas en
  tapas, equirectangulares en el globo). En Globe el anillo polar es
  CONTINUO (radio R = N(W+g)/2π) y cierra también sobre las rendijas de
  `CubeFaceDisplacement`: sus columnas siguen el span de cada luna para que
  la costura con la banda sea hermética; un lado apagado deja su zona polar
  como hueco. Cada tapa tiene su propio fondo y el
  globo las pinta tal cual, sin color ni opacidad añadidos ni sustituciones
  entre lados. El contenido por defecto es `Color` (`CapTopColor`/
  `CapBottomColor`, `*Color2` + gradiente); con `Image` pinta solo la imagen
  de su lado (`CapTopImage`/`CapBottomImage`) y, si falta o falla, cae al
  color de su lado. En el globo la imagen se lee como panorama equirectangular
  y cada lado lleva su banda polar (norte la superior, sur la inferior,
  espejada porque la malla sur va girada 180°; el ajuste se ignora); en las
  tapas planas (Polygon/Cylinder/Star) se escala entera sobre la superficie de
  la tapa. El tamaño del cuadro se captura una vez en Ready desde `sourceSize`
  (píxeles de origen, también con @Nx/SVG; un `Image` devuelve el tamaño ya
  recortado como implícito). `Background` (última opción, append-only) es
  continuidad opcional, nunca de fábrica: pinta el fondo del casco (con Image
  equirect usa el mismo panorama y sus UV equirectangulares sobre la banda
  polar; Color y Gradient usan
  `BackgroundColor`/`BackgroundColor2`/`BackgroundGradientType`; Video cae al
  color).
- `ModelClip` Int 0..99, índice 0-based; solo .glb anima. `ModelExample`
  (default Fox) override de archivo; None devuelve el control a
  `ModelFile`. `InteriorObject`: Off=0, Torus=1.
- `Shape`: Polygon=0, Cylinder=1, Globe=2, Star=3 (append-last). Globe = una
  banda por escritorio (R = N(W+g)/2π; con 1 escritorio el gap se ignora,
  R = W/2π, porque no tiene vecino, sin suelo de 3) cerrada por dos
  casquetes esféricos del mismo radio (parte de la bola).
  `GlobeCapShare` (Int 0..90) es el porcentaje del área de la esfera que
  ocupan los dos casquetes: cada semiángulo es acos(1 − share/100), así que
  el semiángulo de la banda es π/2 − capHalf y la banda completa (180° −
  2·cap) más los dos casquetes suma 180°. Con el 35 % de fábrica el casquete
  son 49.5° y la banda 81°; 50 % da 60°/60°, 70 % 72.5°/35° y 90 %
  84.3°/11°. No hay clamp por escritorio ni borde mínimo: la única perilla es
  `GlobeCapShare`. Con share 0 el casquete mide 0 y la banda cierra los polos;
  con los dos switches apagados el área polar reservada queda como hueco (la
  banda no se extiende y el mesh del casquete no se dibuja). La banda no es
  isométrica: el escritorio se estira a propósito y el estiramiento crece con
  N (0.566·N·banda en 16:9: ≈1.20× con 3 y 4.0× con 10 al 35 % de fábrica);
  ninguna clave lo escala. El radio lleva el gap (R = N(W+g)/2π) pero cada
  luna mide su propio ancho: el span es W/R dentro de una ranura de (W+g)/R,
  así queda una rendija real de g/R entre escritorios (la tapa la cubre por
  arriba). El interior vive en la banda ecuatorial:
  suelo -R/2, huella √(R²-(R/2)²), recortada por la esfera en la superficie
  del agua (`globeGeometry.js` es la fuente de esa banda, la teselación y el
  radio del círculo a una altura). La ALTURA del interior en el globo es la de
  la banda, no el radio de la bola: `globeBandHalfHeight(R, share)` =
  R·sin(π/2 − capHalf) = R·(1 − GlobeCapShare/100), el borde de la luna (el
  auto-fit de modelo/imagen, las props de nieve, la columna de agua/nieve, la
  flora, las burbujas y el cardumen se dimensionan con esa mitad; con el 35 %
  de fábrica es 0.65R, no R). Los switches de tapa no intervienen: solo
  deciden si el área polar reservada se pinta. Las tapas, el plato del suelo y
  el espejo siguen leyendo `wallHalfHeight` (el radio de la bola).
  Star = dos disposiciones por paridad (`starGeometry.js` es la única
  fuente): con 3-4 escritorios y con todo N impar las caras se pliegan en V
  invertida con el nodo en la apotema del anillo (a = (W·cos(tent) + g)/
  (2·tan(π/N)), juego de radios `starRingRadius`/`starOuterRadius`), los
  vértices exteriores dejan g/2 hasta el vértice del N-gono, la arista exterior
  del pliegue más el gap mide un lado del N-gono (el anillo cierra y entre
  paneles quedan g de recorrido por el anillo, g·cos(π/N) en línea recta) y
  la tapa es un engranaje que sigue la esquina del panel y cierra hasta el
  vértice del N-gono (4N vértices con gap, 2N pegados; `capGearGeometry`);
  cada panel vive en su sector angular y solo comparte la arista con el
  siguiente. Con N par ≥ 6 se aplica el layout por punta: un escritorio entero
  se pliega sobre cada punta de la estrella. El contorno tiene 2N vértices
  alternados, N puntos
  exteriores en R_out y N muescas en R_in = k·R_out, con k =
  `StarPointDepth`/100 (Int 40..95, fábrica 70). El
  panel de la punta i abarca los dos lados que se unen en su vértice exterior
  O (muesca anterior → O → muesca siguiente) y cada mitad es un rectángulo
  plano W/2×H: las N caras cubren las 2N aristas del contorno (con g > 0 dejan
  g/2 abierto en cada extremo, la rendija) sin caras negativas, y solo se
  tocan en el vértice interior, que comparte la arista vertical con su vecino.
  El lado mide (W + g)/2 (la mitad del panel W/2 más g/2 de rendija en cada
  extremo), así que R_out = ((W+g)/2)/√(1 + k² − 2k·cos(π/N)); el pliegue sale
  del ángulo de la punta (φ = 2·asin(R_in·sin(π/N)/((W+g)/2))): con k → 1 la
  estrella se aplana hacia el 2N-gono y con k = 0.4 el escritorio se dobla
  fuerte (φ ≈ 34° con 6 escritorios). El nodo va en el pliegue (el vértice
  exterior) y la cámara, las flechas, el clic y los estados apuntan al mismo
  grid de puntas (`faceAzimuth`), porque el panel es simétrico respecto de su
  radial; `Interior.frontAzimuth` usa ese grid. El contorno alterna N puntos
  con N muescas (2N vértices, siempre par) y este layout queda reservado a los
  conteos pares; con N impar se usa el anillo plegado, que cierra por la
  cuerda del pliegue. k más bajo da puntas más afiladas y pliegue más
  profundo; fuera de rango se recorta y un valor basura contesta el 70 % de
  fábrica. UV con la columna 0.5 en el pliegue y 0/1 en los extremos, una cara
  completa por panel. La tapa y el suelo siguen el muro en vez de un disco
  (`capStarGeometry`, `floorGeometry.js`): en la rama por punta el mismo
  polígono 2N; en el plegado la TAPA es un engranaje que sigue la esquina del
  panel (4N con gap, 2N pegados; `capGearGeometry`) y el suelo del tanque
  replica el engranaje 2N con fase 1. `tests/tst_starCrossing.qml` muestrea con SAT
  triángulos reales en 3,4,5,6,7,8,10 y comprueba el muro por muestreo.
  Los núcleos son tangentes a los paneles: el tanque usa el muro menos
  `STAR_WALL_MARGIN` (en la rama por punta, la distancia mínima eje→segmento
  del panel: con gap > 0 el segmento acaba en la esquina del panel y no en la
  muesca), agua/flora/peces viven en el núcleo y
  las puntas de la estrella quedan secas (decisión de diseño).
  `Cube.wallRadius`/`wallHalfHeight` (fachada `wallGeometry.js`) son la
  ÚNICA fuente de tamaño del interior: el cilindro usa su radio, el globo la
  bola, el plegado invertido la arista del pliegue menos el margen de
  tangencia y el plegado por punta su distancia mínima eje→lado menos ese
  margen (el polígono conserva su apotema); agua, lecho, flora, burbujas,
  peces, nieve y luces solo leen esos dos (o sus alias), más la banda del globo
  de `globeGeometry.js`. En el globo `wallHalfHeight` (= R) NO es la altura
  del interior: la columna es la banda (`globeBandHalfHeight`) y solo las
  superficies de cierre (tapas, plato, espejo) leen R.
  Suelo (`floorGeometry.js` es la fuente única): el plano queda
  `FloorDistance` px bajo `-wallHalfHeight`, con un mínimo de 1 px para no
  competir en Z con la tapa inferior. `FloorSize` solo escala la huella
  (mínimo 100 %, así que nunca queda menor que la tapa). La estrella por punta
  dibuja el mismo polígono 2N que su tapa (radios R_out/R_in alternados, sin
  disco); las demás formas dibujan un disco de radio = superficie de cierre:
  tambor y bola su radio, estrella plegada el radio exterior del
  engranaje, polígono el radio de esquina de su tapa (la circunradio del
  N-gono, `hypot(wallRadius, W/2)`) y la hoja media cara (no tiene muro); el
  espejo comparte la malla real de tapas (globo incluido), así nunca sobresale
  del tapete.
  `Preset` (None/Classic/Glued/Cylinder/Atlantis/Snow/Custom) sobreescribe en
  runtime forma, gap, zoom, tapas, fondo, interior y suelo; los valores
  manuales siguen guardados. `PresetName` añade presets de usuario: un JSON
  por nombre en
  `${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/<nombre>.json`
  con exactamente las ocho claves del overlay (enums como índice de kwinrc,
  el resto números/bools). Precedencia clave a clave: archivo de usuario →
  `Preset` de fábrica → valor manual del KCM; una clave ausente o basura cae
  a la capa siguiente y los números pasan por los resolvers. `presets.js` es
  la fuente pura del parse/merge (`parseUserPreset`, `resolvePreset`,
  `userPresetName`); el efecto hace un XMLHttpRequest síncrono sobre
  `Qt.resolvedUrl` de la ruta absoluta, cachea el objeto, lo relee al cambiar
  el nombre y en cada apertura, y ante archivo ausente/roto registra UNA
  advertencia `kube-effect:` y cae al preset de fábrica. Leer `file://`
  exige `QML_XHR_ALLOW_FILE_READ=1` en el entorno de la sesión (mismo gate
  que los .glb del usuario). `scripts/kube-preset.sh` (bash, no interactivo)
  gestiona esos archivos: `list`, `show <nombre>`, `save <nombre>` (foto
  de los ocho valores actuales de kwinrc, con defaults de `main.xml`),
  `load <nombre>` (los escribe en kwinrc y fija `PresetName`; imprime el
  `qdbus6 org.kde.KWin /KWin reconfigure` para aplicarlo) y
  `delete <nombre>` (borra el archivo y limpia `PresetName` si apuntaba a
  él). Nombres: letras, dígitos, espacio, `-` y `_` (sin puntos ni rutas).
  `AutoRotate`/`AutoRotateDelay` giran la cámara
  tras la espera sin input, sin salir del rango de giro.
- Defaults de fábrica: `Floor=true` con `FloorOpacity=0` (espejo puro),
  `Background=Image` con `SkyBox` vacío → HDRI incluido,
  `CubeFaceDisplacement=0` (caras pegadas; >0 separa en toda forma, <0 solo
  solapa en el polígono), `WindowLayering=false`,
  `WindowLayerDeform=true` (las capas siguen la superficie de su cara),
  `FaceOpacity=1`,
  `FaceRotationOpacity`/`WindowLayerRotationOpacity=0.3`,
  `WindowLayerPlateOpacity=0` (sin velo: el agujero de la ventana deja ver
  el interior; se sube a mano si molesta),
  `CapTopOpacity`/`CapBottomOpacity=60`, `STAR_TENT_DEG=20`,
  `StarPointDepth=70`,
  `InteriorSpin=false`, `LowQuality=false` (modelos .glb incluidos; la
  variante efectiva es `lowQualityEffective(requested, modelFailed)` de
  `domain/common/constants/interior.js`: un fallo de carga (sin assimp o
  archivo ilegible) cambia la escena a su variante sprite/simple. El volcado
  se aplica un turno de bucle de eventos después del fallo (un Loader no
  puede borrar su propio delegate dentro de su handler de estado) y queda
  fijo por activación, con una línea `kube-effect:` por subsistema afectado
  (acuario, bola, flora) que nombra assimp; la flora sigue leyendo .glb y
  necesita assimp),
  `InteriorSource=Atlantis`, `ModelExample=Fox`, `ModelScale=0.8`,
  `AtlantisFishCount=7`, `AtlantisFishSize=9`, `AtlantisFishSpeed=1.0`,
  `attack: ""` en todas las especies (evento de proximidad apagado).
  `Cube.volumeClosed` (gate del interior y de las tapas) solo es cierto
  donde el sólido cierra: Polygon 3+, el tambor siempre
  (3 slots), Star 3+ (anillo plegado o polígono) y Globe con malla; falso en
  la hoja plana y en Star con 1-2 escritorios, donde el acuario/la bola de
  nieve no pintan nada.

## Verificación

`scripts/verify.sh` (exit 0 = verde; `--fix` aplica qmlformat):

1. qmllint: errores fuera; warnings solo en
   `ALLOWED='import unused-imports id-shadows-member property-override unresolved-type'`.
   `unqualified` y `missing-property` NO se admiten: el ruido de runtime se
   silencia con `qmllint disable` en el sitio, nunca ampliando ALLOWED.
   Corre con `-I tools/kwin-stub` (stub de lint de `org.kde.kwin`; no viaja
   en `package/`).
2. qmlformat (IndentWidth=2, `.qmlformat.ini`).
3. xmllint `config.ui`/`main.xml`; 4. JSON de `metadata.json`;
   5. `check-schema.py` (contratos de arriba; requiere Python 3.11+);
   5b. `hunt-free-vars.py`: variables libres y TDZ en cuerpos JS de QML
   (qmllint no modela el ámbito local; una ReferenceError congela la escena
   en silencio);
   5c. `check-qml-keys.py`: `Keys.on<Nombre>Pressed/Released` solo con las
   teclas documentadas; el objeto adjunto `Keys` no tiene señal por letra y
   un `onJPressed` deja el efecto sin cargar;
   6. `bash -n` de `kwin-nested-test.sh`, `kube-preset.sh` e
   `install.sh`;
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

**Visor de sólidos:** `scripts/view-solid.qml` es una herramienta de
desarrollo offline (no viaja en `package/`): renderiza una forma con los
mismos generadores de `Cube.qml` y guarda un PNG. Necesita sesión gráfica
real (GL), no corre bajo `qmltestrunner`:

```sh
/usr/lib/qt6/bin/qml scripts/view-solid.qml -- /tmp/solid.png globe 8
```

**Alcance real de la suite:** `tests/tst_*.qml` solo ejercita la lógica
pura (Boids, contención, soak de 60 s, arcos/tapas, glTF, fit, defaults y
resolvers); no ejecuta componentes QML ni el API de KWin. El verde de la
suite no sustituye `hunt-free-vars.py` ni la prueba en el anidado; los
journal del compositor son la fuente de verdad para ReferenceError/TypeError.

Guardas que la suite no cubre: `QtObject` inline borra tipos para qmllint
(`missing-property` en cada uso; agrupar con componentes tipados);
`hunt-free-vars.py` no modela cuerpos de handlers QML (`onLoaded:`/
`onStatusChanged:`, revisar a mano); extraer un componente deja refs
cruzadas (`item.*` contra props del destino). Identificador libre, TDZ,
extents mal asumidos y defaults desalineados los cazan el gate, los tests y
la prueba en el anidado.

## Arnés anidado

`scripts/kwin-nested-test.sh`: KWin anidado 1600x900 como instalación
limpia (kwinrc de fábrica, 3 escritorios, el mínimo del acuario, apps por
cara, plasmashell, D-Bus/XDG aislados en `${TMPDIR:-/tmp}`). Meta+C no llega
(el host se lo queda): usa `Meta+Shift+C` (`KUBE_NESTED_SHORTCUT`). Env:
`KUBE_NESTED_DESKTOPS`,
`KUBE_NESTED_CONFIG=clean|host`, `KUBE_NESTED_INHERIT_EFFECT_SECTION=1`,
`KUBE_NESTED_WALLPAPER`, `KUBE_NESTED_APPS`, `KUBE_NESTED_LOG_RULES`,
`KUBE_NESTED_WAYLAND_DEBUG=1`, `KUBE_NESTED_IMPORT_TRACE=1`,
`KUBE_NESTED_KEEP_EFFECTS`, `KUBE_NESTED_OUTPUTS` (salidas extra, def. 1).
Flags: `--no-plasma`, `--no-apps`, `--all`, `--with-plasma`,
`--no-test-wallpaper`, `--no-follow`, `--help`. No toma capturas.
Journal: `journalctl --user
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

## Instalación

`scripts/install.sh` (bash, `set -u`, sin preguntas con `--yes`): detecta
distro y gestor (`pacman`/`apt`/`dnf`/`zypper`; otra = lista exacta de
paquetes y exit 2), exige KWin 6.5+ y Qt 6.9+ (`kwin_wayland --version`,
`qtpaths6 --qt-version`/`qmake6 -query QT_VERSION`), instala las
dependencias, añade el efecto con `kpackagetool6` (`--install`/`--upgrade`;
`--system` = `--global` + `/etc/xdg/kwinrc`) y fija `LowQuality=false` y
`kube-effectEnabled=true` con `kwriteconfig6`. Un nombre de paquete que no
resuelva avisa y sigue, no tumba la transacción.

Corre desde el checkout o pipeado (`curl … | bash`). Con el script en un
archivo y `../package/metadata.json` al lado instala ese árbol; si no (pipe,
o `package/` ausente) trae el fuente a un `mktemp -d` con trap (nunca al
directorio actual): `git clone --depth 1` de la rama POR DEFECTO (sin
`--branch`; re-ejecutar actualiza porque el efecto ya instalado va con
`--upgrade`), y el tarball de GitHub (`/archive/<rama>.tar.gz`, la rama de
`git ls-remote --symref … HEAD`, o `main` si no hay git) con `curl`+`tar`
si falta git. `KUBE_REF`/`--ref` son opcionales y fijan un tag o una rama;
`KUBE_SRC` fuerza un árbol local (tests/dry-run) y `KUBE_REPO` cambia el
repo. `--dry-run` imprime cada comando sin tocar nada y no clona.
stdin nunca se lee: los prompts y sudo usan `/dev/tty` (sin tty = `--yes`),
y los comandos de red corren con `</dev/null`.

## Licencia

Código, configuración, docs, capturas y texturas procedurales propias:
GPL-3.0-or-later (Cesar Guzman). Los archivos derivados del ejemplo QML de
KDE conservan el copyright de Vlad Zahorodnii y van con la misma licencia
(la CC0 original permitía relicenciar). Assets externos: CC0-1.0 o CC BY 4.0,
con atribución en `REUSE.toml`, `docs/ATTRIBUTIONS.md` y los README;
`metadata.json` declara `GPL-3.0-or-later AND CC0-1.0 AND CC-BY-4.0`.

## Pitfalls

- **Error JS en un cuerpo QML congela la escena en silencio** (QML registra
  y sigue): gate estático `hunt-free-vars.py` + journal del anidado.
- **KWin cachea el QML por proceso compositor**: tras cambiar QML hay que
  reiniciar KWin; recargar el efecto no basta.
- **Reinstalar el paquete no carga el efecto**: `qdbus6 org.kde.KWin
  /Effects org.kde.kwin.Effects.loadEffect kube-effect` y confirmar con
  `isEffectLoaded`.
- **assimp es opcional en qt6-quick3d y sin él Qt rechaza todo .glb**:
  `pacman -S assimp` / `dnf install assimp` / `apt install libassimp5` /
  `zypper install libassimp6` (Tumbleweed trae assimp 6). `InteriorModel`
  nombra la causa en journal y el acuario/la bola de nieve pasan solos a su
  variante sprite/simple (`lowQualityEffective`), una vez por activación.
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
