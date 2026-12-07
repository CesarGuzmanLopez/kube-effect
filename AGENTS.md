# AGENTS.md — kube-effect

Efecto de escritorio para KWin (cubo de escritorios, clon del cubo virgen de
KDE) en QML puro con QtQuick3D. Id `kube-effect`. Sin compilación y sin
módulo nativo: el artefacto es `package/` (KPackage type `KWin/Effect`) y
solo eso sube a la KDE Store. Solo Wayland. Docs en español; código y
comentarios en inglés; `config.ui` en inglés (fuente i18n) con traducciones
en `po/`. Un cambio por vez, verificado antes de pasar al siguiente.

## Reglas

- Solo QML/JS en `package/`, más los assets binarios (jpg/png/exr) de
  `contents/backgrounds/` y los modelos de ejemplo (glb/gltf/obj/bin/mtl/png)
  de `contents/examples/`. Nada de C++, CMake ni pasos de build: cubo,
  cilindro, tapas, capas de ventana, interior y suelo espejo se logran en
  runtime con QtQuick3D puro.
- Un `Repeater3D` cuyo `model` es un int o un array JS destruye y recrea
  CADA delegate cuando cambia el valor: el modelo nunca se crece con un
  contador. La escena se instancia una sola vez con un modelo estable
  (`fishState.length`, `plan.pieces`) y la aparición progresiva es un Timer
  por delegate que solo cambia `modelFile` de "" a la URL real. El reloj del
  acuario solo corre con el efecto visible (`sceneActive`): el acuario
  cargado pero cerrado no cuesta trabajo de compositor.
- **Solo Wayland**. Nada de X11/Xwayland ni rutas de compatibilidad.
- **Las pruebas visuales las hace el usuario** en su sesión (o en un
  `kwin_wayland --replace`/anidado que él arranque). El agente no saca
  capturas salvo que se pidan explícitamente.
- Antes de implementar, acordar el alcance; al terminar, `scripts/verify.sh`
  en verde y el gate Sonar OK.
- Comentarios en inglés, solo código vivo y contrato vigente en presente.
  Nada de narrar el pasado ("antes…", fechas de medidas, gates retirados) ni
  de referenciar código muerto; los bloques gigantes van en pocas líneas.
- Sin commit sin la verificación visual del usuario cuando cambie el render.

## Mapa del repo

### `package/` — el artefacto de la tienda

- `metadata.json` — `KPackageStructure=KWin/Effect`,
  `X-Plasma-API=declarativescript`,
  `X-KDE-ConfigModule=kcm_kwin4_genericscripted`, `X-KWin-Border-Activate`,
  `X-KWin-Config-TranslationDomain=kwin_effect_kube_effect`, `KPlugin.Version`
  (el `versionLabel` del KCM se contrasta contra él).
- `contents/config/main.xml` — esquema KConfigXT: 102 entries, 23 enums.
- `contents/ui/config.ui` — KCM genérico: 102 widgets `kcfg_*`, 150 celdas de
  QFormLayout (lo que imprime `check-schema.py`; las páginas de escena y los
  degradados van en QGridLayout), `<connections>` señal→slot, sin lógica
  propia. 6 pestañas: General (Shape, Geometry, Quality, Activation, Keyboard
  shortcut), Background, Appearance (faces, caps, floor/reflection), Windows,
  Interior, Advanced (dim, screen, diagnostics, install/dependencies, animated
  models env command, About). Los campos que dependen de un switch (tapas,
  suelo, capas de ventana, dim, breach, patrón de luces) se ocultan con él vía
  `<connections>` (sigue declarativo, sin lógica).
- `contents/locale/<lang>/LC_MESSAGES/*.mo` — catálogos compilados (6 idiomas).
- `contents/backgrounds/default-360.exr` — HDRI 360 incluido (2:1,
  1024×512, Poly Haven CC0): fondo de instalación por defecto cuando
  `Background=Image` y `SkyBox` vacío (`Constants.DEFAULT_PANORAMA_PATH`);
  `default-360.jpg` es el mismo HDRI tone-mapeado a 8 bits para previews.
  El EXR necesita el plugin de imagen de Qt (`qt6-imageformats`).
- `contents/backgrounds/default-360.jpg` — el mismo HDRI tone-mapeado a
  8 bits; preview de la documentación, no el fondo runtime.
- `contents/backgrounds/snow-01.jpg` — textura de nieve (Poly Haven, CC0)
  del suelo de la bola de nieve navideña.
- `contents/backgrounds/snow-flake.png` — sprite del copo (cristal de seis
  brazos, 96 px RGBA, CC0 propia); es el billboard de cada copo.
- `contents/backgrounds/sand-composite.jpg` — textura del suelo marino del
  acuario (`AtlantisSeabed.qml`); viaja por la regla store-only.
- `contents/examples/` — 3 modelos de ejemplo seleccionables en el KCM
  (`ModelExample`): melatonina, pez payaso y zorro, un .glb binario por
  modelo (3 archivos, ~1,4 MB). La melatonina es salida RDKit
  (ETKDGv3+MMFF sobre la estructura PubChem CID 896; el SDF de provenance
  NO viaja en el paquete); el pez payaso es el Sea Fish de Vinish.dev
  (CC BY 4.0, atribución embebida en clownfish.glb), animado con 2 clips;
  el zorro es el sample Khronos CC-BY 4.0 (atribución embebida en
  fox.glb), animado con 3 clips. Default: `Fox`.
  Los .gltf/.obj siguen soportados por archivo propio (`ModelFile`).
- `contents/examples/` además guarda los assets del acuario Atlantis:
  el pool de **9 modelos** de pez (`FISH_POOL` en `atlantisConstants.js`):
  clownfish y seahorse (Vinish.dev **CC BY 4.0**), clownfish-vuena y
  sea-turtle-vuena (Vuena "Cute Pets & Wildlife: Ocean & Sea Life",
  **CC0 1.0** con waiver en el LICENSE del pack), reef-fish, reef-shark,
  manta-ray y sea-turtle (tevy / Iñaki Ruiz Salinas, **CC0 1.0**), más
  reef-fish-vinish (el antiguo reef-fish de Vinish, conservado como novena
  especie). Todos los clips de nado se piden POR NOMBRE y rotan cada 4-11 s:
  `swim`/`swim_fast` (Vuena y tevy), `swim`/`glide` (manta y tortuga tevy),
  `Swim`/`Idle` o `Swim` (Vinish). Los tevy venían con meshopt + KTX2
  (ilegibles para RuntimeLoader): se decodificó meshopt, se convirtió KTX2 a
  PNG y las rotaciones normalizadas se reescribieron a float32; al .glb de
  Vuena se le quitó el nodo LOD1 (Qt pinta todos los nodos de escena) y su
  albedo 2048 bajó a 512; las texturas tevy grandes se limitaron a 256
  (los peces se ven a ~100-200 px). Todos los archivos quedan < 600 KB.
  `AtlantisFishCount` default 10, tope 40: con ≤9 especies distintas, por
  encima se reparten cíclicamente. La flora vuelve como decoración ESTÁTICA
  (hierba `grass1-3`, rocas `rock1-3` y corales CC0 de tevy
  brain/staghorn/table) sobre el suelo marino, sin sway ni reloj (ver el bug
  documentado en `atlantisFlora.js`). Los corales de tevy también venían con
  meshopt + KTX2: se reexportaron por Blender sin texturas (ilegibles) y se
  tiñen por especie en `atlantisFlora.js`. El sustrato es arena compuesta CC0 con
  relieve estático sembrado, `bubble-1.png` (billboard de burbujas, pool
  fijo de 12) y la lámina de agua usa `backgrounds/water-surface.png`
  (cáusticas procedurales propias, CC0).

### `contents/ui/` — 54 archivos (33 .qml + 20 .js + config.ui)

Escena y sólido:

- `main.qml` — SceneEffect raíz (KWin ScriptedEffect); monta la escena. UN
  `ShortcutHandler` con `Meta+C` (la tecla del cubo clásico, al que sustituye),
  reasignable en Preferencias → Atajos. `Meta+Shift+C` es SOLO el atajo por
  defecto del arnés anidado (`KUBE_NESTED_SHORTCUT`), no del efecto.
- `Cube.qml` — el sólido: N-gono/cilindro con huecos de ventana.
- `CubeFace.qml` — una cara + su pila de capas de ventana.
- `CapsPair.qml` — tapas superior e inferior, cada una con su
  configuración directa.
- `ScreenView.qml` / `DesktopView.qml` — una vista por pantalla / por
  escritorio (una cara).
- `CubeCameraController.qml` — cámara.
- `SpinNode.qml` — giro lento propio (lo montan preset, imagen y modelo de
  archivo del interior).

Fondo del casco (`Hull*`):

- `HullBackground.qml` — capa base; elige color/gradiente/imagen/vídeo por
  `Background` y degrada vía Loader.
- `HullGradient.qml` — degradado lineal (rectángulo+gradiente).
- `HullRadial.qml` — degradado radial (único import de QtQuick.Shapes).
- `HullVideo.qml` — vídeo del casco (único import de QtMultimedia).

Interior y suelo:

- `Interior.qml` — objeto interior decorativo (una sola fuente activa:
  `InteriorSource`), anclas, offsets, marco, rotación; override con el
  ejemplo incluido (`ModelExample`); fuente `Atlantis` (acuario) con gate
  de volumen `Atlantis.atlantisVolumeOk(faceCount, isSheet)` (`faceCount >= 3
  && !isSheet`): con 1–2 escritorios (hoja) no pinta nada (paridad virgen).
- `InteriorModel.qml` — modelo .glb/.gltf/.obj (único import de
  QtQuick3D.AssetUtils); aislado en Loader para degradar sin el módulo.
  Reproduce clips del .glb animado (player propio: lectura XHR gateada,
  Timer 16 ms, joints por objectName; ver Pitfalls) y expone `clipName`
  (clip pedido POR NOMBRE; sin fallback ciego al índice 0), `motionGain`
  (0..1: slerp de cada rotación hacia la pose REST; 1 = clip tal cual),
  `playback` (pose estática sin leer bytes) y `mirrorCopy`/`mirrorStrength`
  (fade del reflejo). Los modelos incluidos leen sus clips de
  `modelBytes.js` (sin XHR); solo un archivo del usuario pasa por
  `XMLHttpRequest`.
- `InteriorTorus.qml` — preset toro (único import de QtQuick3D.Helpers);
  los presets del objeto interior son SOLO Off+Torus (`InteriorObject`
  reindexado Off=0/Torus=1).
- `Floor.qml` / `FloorMirror.qml` — tapete semitransparente y reflejo
  geométrico (copia volteada, sin pases post). El espejo replica casco, tapas
  (`capsSource`: mesh y valores resueltos compartidos), quads e interior; cada
  copia pinta con material Blend propio sobre las capturas compartidas (fade
  por instancia con `strength`: el material real, compartido por identidad,
  no puede desvanecer solo el reflejo). El acuario reflejado NO simula un
  segundo cardumen: su `Aquarium` sigue los transforms del original (una
  sola simulación Boids, pose estática en la copia).

Acuario Atlantis (fuente `InteriorSource.Atlantis`):

- `Aquarium.qml` — cardumen de N `InteriorModel` (.glb animados, clip
  pedido POR NOMBRE y rotado por `atlantisBehavior.js`) movidos por
  `atlantisSwim.js`; nodos hijos del bloque (el espejo los voltea); seguidor
  espejo sin segundo Boids: el espejo NO añade su propio volteo, porque el
  bloque reflejado ya cuelga del nodo (1, -1, 1) de `FloorMirror` (un segundo
  -1 en el delegate lo cancelaba y los peces reflejados nadaban derechos). El
  delegado líder cae al sprite cuando
  `LowQuality`, el Loader falla (`Loader.Error`) o `InteriorModel.modelFailed`
  (RuntimeLoader Error, p. ej. sin assimp); el delegado espejo copia
  `leaderNode.fallback && leaderNode.shown` (nunca decide por su cuenta), así
  un pez de baja calidad no aparece en un tanque de alta; ambos usan el mismo
  sprite (`fishSpriteEuler` / `mirrorSpriteEuler` en el marco volteado). El
  líder pinta con `alphaMode: Mask` (pasada opaca: escribe y prueba
  profundidad, así la cara de delante lo tapa de verdad); el espejo hereda
  el material, se desvanece con `mirrorStrength` y **invierte el lado que
  descarta** (`BackFace` ↔ `FrontFace`): el espejo es una escala negativa,
  así que el winding va al revés; sin invertir se veía la cáscara de atrás
  (pez hueco) y con `NoCulling` el interior. La copia del espejo corre un
  escalón de LOD más grueso (`Interior.lodBias: 1`). Los saltos se contienen con los MISMOS
  extents del cuerpo y el arco se limita al aire bajo la tapa
  (`topY - alto`), así un pez nunca cruza el cristal. `disturbance` (0..1) llega por
  `ScreenView → Cube.interiorDisturbance → Interior.disturbance → Aquarium`:
  escala el cruise (`1 + 1.6d`), dispara saltos de pánico (`d * 0.35/s`), el
  oleaje crece con él y al cruzar 0.4 sale una ráfaga de burbujas. Cada pez surfea
  además un `surge` seeded (cada 8–20 s, 1.6–2.2x durante 0.6–1.2 s) y banca
  el cuerpo con la tasa de giro (roll ±18°, historial reseteado en cada
  salto). Un pez en descanso queda exento del no-solape, despierta con
  `d > 0.6` o un empujón > 12 px, y su punto en la arena guarda 1,2 cuerpos
  de otro descanso. La caja contain-fit de cada pez ES el body: alto
  `budget * variant.height`, largo/fondo `budget * FISH_BODY_ASPECT *
  variant.height` (`FISH_BODY_ASPECT = 2.4`), así cada especie cae en la
  misma banda de tamaño y `AtlantisFishSize` se lee como la altura visible.
  La contención usa los extents REALES post-fit del holder (radio horizontal
  = mitad de la diagonal horizontal, más media altura para el clamp
  vertical), no un body asumido. La huella horizontal es el CÍRCULO
  inscrito (`apotema − margen`) y no los semiplanos de cada cara: ambos
  semiplanos admiten la esquina entre dos caras, donde las caras van
  separadas por `CubeFaceDisplacement` y dejan una costura; un pez aparcado
  ahí se veía por la ranura, sobre el escritorio. El empuje de pared
  (`wallRepulsion`) usa ESE MISMO círculo: cuando empujaba por distancia a
  cara y la contención por círculo, en las diagonales el pez llegaba al
  límite con `push = 0`, el clamp le anulaba el movimiento y se quedaba
  pegado al cristal con su rumbo de salida («cardumen estático»).
  En `LowQuality` no hay holder: se contiene el CUERPO visible (caja
  `lado × alto`), no el quad transparente — `radio = 0.5·√(lado² +
  alto²)`, `media altura = alto/2` — o el margen reserva una esfera 40 %
  mayor y el cardumen se queda en el centro.
- `AtlantisBubbles.qml` — pool fijo de 12 burbujas declarativo: una
  `Texture` + un `PrincipledMaterial` compartidos y un `Repeater3D`
  (`model: bubblesOn ? poolSize : 0`) cuyos delegates son `Node`s con un
  `Model` `#Rectangle`; el estado físico es solo datos y
  `register`/`unregister` mantienen el array de nodos por índice (sin
  `Qt.createQmlObject`/`destroy()`). Emisión periódica SOLO desde el fondo
  (esquinas del polígono/disco e interiores seeded), avanzada por el reloj
  único de `Interior.tickAll` (no tiene Timer propio; un dt ausente se ignora).
  `burst(n)` relanza hasta n burbujas ociosas del MISMO pool (nunca crea nodos
  ni supera `poolSize`) desde la arena, con retardo corto y subida rápida.
- `ChristmasScene.qml` — bola de nieve navideña (`InteriorSource.Christmas`):
  árbol central decorado con estrella, pinos nevados, regalos, muñeco de
  nieve y Papá Noel opcionales, luces y suelo de nieve. El bloque de baja
  calidad incluye un Papá Noel procedural (cuerpo cónico, cinturón, cabeza,
  gorro, pompón). Todo estático (`playback:false`), colocación seeded de
  `christmasPlan.js`. Recibe
  `mirrorCopy`/`mirrorStrength`: el suelo, los props, la nieve y las luces
  del reflejo llevan la fuerza del espejo, así el suelo reflejado es una
  lámina translúcida y no un bloque sólido (la esfera real queda opaca).
- `ChristmasLights.qml` / `lights.js` — tendedero y luces del árbol: DOS
  guirnaldas colgadas entre esquinas ADYACENTES del sólido (nunca la
  diagonal, que cruzaría el árbol; `rowCorner` avanza una esquina) con dos
  postes, cable segmentado con caída y 12 bombillas cada una, más la hélice
  de 40 bombillas alrededor del árbol. Paleta sembrada de 6 colores y 12
  materiales compartidos (encendido/apagado por color); el patrón
  (Steady/Blink/Chase/Twinkle) es puro en `lights.js` y lo avanza el reloj
  del acuario. Procedural a propósito: ningún modelo libre cambia su emisión
  solo y los GLB de tendedero pesan 1–3 MB de cable.
- `Snowfall.qml` / `snowfall.js` — nieve que cae: pool FIJO de copos
  billboard con sprite (`backgrounds/snow-flake.png`, hasta 120 al 100 % de
  densidad), física pura en `snowfall.js`, avanzada por el reloj del acuario;
  `disturbance` relanza la pila posada, acelera la caída y añade viento
  lateral (agitar el cubo), y los copos posados son la capa acumulada.
- `christmasConstants.js` / `christmasPlan.js` — tabla de props (`examples/xmas/`),
  resolvers defensivos y plan seeded puro (sin escena) de la bola de nieve.
- `AtlantisFlora.qml` — decoración estática declarativa (Repeater3D):
  hierba/rocas/corales apoyados en el suelo, `playback:false` (sin leer
  bytes, sin reloj, sin sway), reparto seeded por `atlantisFlora.js`.
- `AtlantisWater.qml` / `AtlantisSeabed.qml` — láminas de agua/suelo sobre
  la silueta de tapa (mesh tras Loader, `geometryCount`); degradan sin
  Helpers. El agua recompone su amplitud en CUATRO escalones con
  `rebuildMesh()` según `disturbance` (sin rehacer los buffers del mesh:
  `AtlantisWaterMesh.retune`), así el oleaje crece con el giro rápido.
- `AtlantisWaterMesh.qml` — holder del mesh compartido (silueta de tapa vía
  `capGeometry.js`), reutilizado por agua y suelo.

Capas de ventana (`Layer*`):

- `WindowLayers.qml` — capas 3D opt-in (cada ventana delante de su cara).
- `LayerQuad.qml` — la ventana plana: un quad `#Rectangle` con el crop de
  la captura.

Las capas son SIEMPRE planas (sin grosor ni canto): la opacidad de la pila
es el único fundido y `WindowLayerShadow` recorta la captura (banda de
sombra).

Mallas y otros:

- `Cap.qml`, `CapMesh.qml` — la tapa (color, degradado o imagen local).
- `CylinderArcMesh.qml` — arco cilíndrico compartido por todas las caras.
- `VideoDome.qml` — vídeo 360 equirectangular (SkyBox).
- `DebugHud.qml` — HUD de depuración.

JS puro (sin imports de KWin ni escena):

- `constants.js` — enums y escalares; `DEFAULT_*` = defaults NO-enum del
  esquema. Contrato con `main.xml` (ver Contratos).
- `edges.js` — parser de bordes de pantalla: convención KCM 1..8 → enum
  0-based de KWin (`TopEdge=0`).
- `layerGeometry.js` — fórmulas de profundidad de capas, LOD del cubo y
  clamps kwinrc de `WindowLayer*`.
- `arcGeometry.js` — generador de arcos cilíndricos (detrás de
  `CylinderArcMesh.qml`).
- `capGeometry.js` — generador de tapas (detrás de `CapMesh.qml`).
- `gltfAnimation.js` — lector de animaciones glTF: parseo del contenedor
  .glb (JSON+BIN), clips como canales muestreados y sampling LINEAR/STEP
  (slerp en rotación) y `clipNames` para resolver clips por nombre; detrás
  del player de `InteriorModel.qml`.
- `modelBytes.js` — GENERADO: clips de los `.glb` incluidos en base64 (solo
  animación), leídos sin XHR. Lo reescribe `scripts/gen-model-bytes.py`.
- `interiorGeometry.js` — contain-fit del modelo de archivo en los 3 ejes
  (alto/ancho/profundo del volumen interior); detrás de `InteriorModel.qml`.
- `atlantisConstants.js` — resolvers Atlantis (fishCount/fishSize/seed/…), el
  gate `atlantisVolumeOk` y el gate de disturbio `spinDisturbance`
  (70 °/s de umbral, 260 °/s saturación); namespace aparte para no crecer
  `constants.js`.
- `atlantisGeometry.js` — huella del sólido: normales de cara, esquinas del
  polígono/disco, muestreo uniforme en área y predicados de contención.
- `atlantisSwim.js` — Boids (separación/alineación/cohesión + evitación de
  paredes por semiplanos/radio) con rejilla espacial de vecinos; cada pez
  persigue un `target` wander seeded dentro del círculo inscrito, redibujado
  en tiempos exponenciales por pez (media 6 s, 2–14 s), y la alineación es
  topológica (los `TOP_K` vecinos más cercanos, nunca toda la escuela). El
  tick es Jacobi (`beginTick`/snapshot) y el orden de visita es aleatorio
  seeded: ningún pez lee un giro recién hecho por otro en el mismo tick.
  Pesos, límite de giro y crucero llevan un rasgo seeded ±20 %, más ruido de
  rumbo tipo Vicsek. Pasada dura de no-solape (hasta 6 relajaciones, clamp por
  pase; pares con un pez en salto o en descanso se saltan) y gates puros del
  descanso (`restAllowed`/`restDisturbed`/`restPushed`/`restSpotFree`).
- `atlantisBehavior.js` — horario seeded de clips por pez (4-11 s), descanso
  y `surge` (8–20 s, 1.6–2.2x, 0.6–1.2 s) más el evento de ataque de
  proximidad (desactivado por `attack: ""`), puro y testeable.
- `atlantisFlora.js` — plan seeded de hierba/rocas/corales estáticos en el
  borde del suelo; documenta por qué el sway de la planta entera era el bug.
- `atlantisSubstrate.js` — relieve estático de la arena (altura bajo cada
  pieza).

### Herramientas

- `README.md` / `README.es.md` — presentación corta (una línea, galería de
  capturas, instalación, requisitos, lo que trae, créditos con las
  atribuciones). `docs/` guarda `docs/screenshots/` y
  `docs/ATTRIBUTIONS.md` (tabla completa de cada asset externo); la
  referencia de ajustes es el propio KCM y el contrato `check-schema.py`.
- `LICENSES/` — solo los textos usados: `CC0-1.0.txt` y `CC-BY-4.0.txt`.
  `REUSE.toml` anota copyright y licencia de cada fichero sin cabecera SPDX.
- `scripts/verify.sh` — batería completa (ver Verificación). `--fix` aplica
  `qmlformat`.
- `scripts/lint-all.sh` — pasada archivo por archivo: qmllint con el stub,
  ruff + py_compile, `bash -n`, xmllint, json.tool, msgfmt y los ficheros de
  configuración de LSP.
- `scripts/build-release.sh` — empaqueta el tarball de la KDE Store (ver
  Build & release).
- `scripts/check-schema.py` — contrato `main.xml ↔ config.ui ↔ constants.js`.
- `scripts/gen-model-bytes.py` — reescribe `contents/ui/modelBytes.js`
  (base64 de los clips de los .glb incluidos). `verify.sh` falla si está
  viejo y `build-release.sh` lo regenera antes de empaquetar.
- `scripts/i18n.py` — `extract [--output FILE]` regenera `po/messages.pot`
  (o el archivo dado); `build` compila `po/*.po` a
  `package/contents/locale/<lang>/LC_MESSAGES/*.mo`.
- `scripts/kwin-nested-test.sh` — KWin anidado para la prueba visual.
- `tools/kwin-stub/` — typeinfo de `org.kde.kwin` solo para lint/LSP.
- `tests/` — suite qmltestrunner (lógica pura).

## Contratos

`scripts/check-schema.py` valida que el KCM genérico no desincronice el
esquema con los widgets y `constants.js` (una elección reordenada o una
tabla desincronizada cambia en silencio lo que ve cada usuario):

- cada default Enum es uno de sus choices y los nombres de choice son únicos;
- `constants.js` refleja `main.xml`: mismos nombres de enum, mismo orden,
  índices 0..n-1;
- cada entry tiene exactamente un widget `kcfg_*` y viceversa;
- cada clase de widget casa con el tipo del entry (Url→`KUrlRequester`,
  Color→`KColorButton`, Int→`QSlider`/`QSpinBox`, Double→`QDoubleSpinBox`,
  Enum→`QComboBox`, Bool→`QCheckBox`, String→`QLineEdit`);
- dos items no comparten celda (row, column) en un QFormLayout (el segundo se
  descarta); se recorre recursivo (tabs, scrolls, group boxes);
- los combos Enum listan las choices en orden del esquema;
- los rangos (QSlider/spin) usan min/max del esquema cuando se declaran;
- los `<connections>` referencian widgets existentes (QUiLoader descarta en
  silencio una conexión a un typo);
- nombres de `<entry>` únicos en `main.xml`;
- `versionLabel` == `"kube-effect "` + `KPlugin.Version` de
  `metadata.json`;
- cada combo Enum que maneja un QStackedWidget tiene una página por choice y
  la página i menciona el choice i (texto normalizado con `norm`, lo valida
  `check_stack_page_order`).

Defaults NO-enum: `check-schema.py` contrasta los valores contra las
constantes `DEFAULT_*` de `constants.js` (alias cortos en
`DEFAULT_CONSTANT_ALIASES`). Requiere Python 3.11+.

`edges.js`: el KCM guarda la convención de usuario 1..8 (1=Top …
8=TopLeft) como string; `edges.js` la parsea y mapea al enum 0-based de KWin
(`TopEdge=0`). Índices 0-based en todos los mapeos de bordes.

`ModelClip`: Int 0..99 (default 0), índice 0-based del clip glTF que
reproduce el modelo activo (archivo propio o ejemplo); `Constants.modelClip` redondea y acota
(garbage → 0). Solo .glb binario anima; un índice fuera de los clips del
archivo deja la pose estática. Morph targets y CUBICSPLINE quedan fuera.

`ModelExample`: Enum (default `Fox`) que elige un ejemplo incluido
(`contents/examples/`) como override de la fuente del modelo del
interior; `None` devuelve el control al `ModelFile` manual.
`Constants.modelExample` es defensivo (garbage/null → el default del
esquema, `Fox`) y `Constants.examplePath` da la ruta relativa a
`contents/` (None → ""); `Interior.qml` la resuelve con
`Qt.resolvedUrl("../" + path)` y solo .glb binario anima (player glTF).
Un ejemplo por modelo, los 3 .glb incluidos; .gltf/.obj siguen soportados
por archivo propio (`ModelFile`), estáticos. En el KCM es el selector
único de fuente («Model source:»): el combo maneja `modelSourceStack`
(4 páginas en orden del enum, conexión
`currentIndexChanged(int)`→`setCurrentIndex(int)`).
La página 0 (`None`, etiqueta «Custom file… (None)»: el contrato exige que
el texto del item contenga el nombre del choice) lleva el `kcfg_ModelFile`
y su hint de formatos; las páginas 1..3 llevan un hint por ejemplo y el
campo de archivo queda oculto (exclusividad visible). `kcfg_ModelClip`
queda en `modelPage` fuera del stack (aplica a archivo y ejemplo);
`kcfg_ModelScale` sigue en `objectForm` (aplica a modelo, imagen y forma) y
`modelSizeHint` en `modelPage` lo señala desde el stack (el spin vive debajo
de las páginas, en la misma pestaña Interior). Los índices del enum se
remapean libremente: la regla append-last protege kwinrc PUBLICADOS y el
proyecto aún no se publica.

`InteriorObject`: el preset del objeto interior (`InteriorSource=Shape`)
pinta UN solo built-in, el toro; el enum quedó reindexado a Off=0/Torus=1
(índices guardados en kwinrc; proyecto sin publicar → remapeo libre).
`constants.js` lo refleja en el mismo orden.

Bola de nieve navideña (`InteriorSource.Christmas=5`, append-last, aparece
bajo «Aquarium (Atlantis)» en el KCM): mismo gate de volumen que el acuario
(`atlantisVolumeOk`), props CC0/CC-BY en `contents/examples/xmas/` (atribuciones
en los créditos de `README.md`) y claves append-last `ChristmasTrees` (0..12,
default 4: árbol central + pinos), `ChristmasGifts` (0..12, default 5),
`ChristmasSnow` (0..100, default 60), `ChristmasSnowman` (true),
`ChristmasSanta` (false), `ChristmasLights` (true), `ChristmasGround` (true) y
`ChristmasSeed` (0..999999). El espejo recibe las mismas claves para no pintar
un globo distinto al líder.

Acuario Atlantis (`InteriorSource.Atlantis=4`, append-last): solo pinta con
volumen cerrado — `Atlantis.atlantisVolumeOk(faceCount, isSheet)` exige
`faceCount >= 3 && !isSheet` (solo la hoja 2D no pinta, paridad virgen). El
gate cuenta ESCRITORIOS: un cilindro de 2 escritorios (drum cerrado, isSheet
false) tampoco pinta acuario.
`AtlantisFishCount` Int 1..40 (default 10); `AtlantisFishSize` Int 4..60
(default 14, % de la altura interior); `AtlantisFishSpeed` Double 0.0..5.0
(default 1.0, escala real: `atlantisFishSpeed` la mapea por tramos, 0 →
0.25x, 1 → 1x, 5 → 2.5x, monótona; `atlantisSwim.js` computa
`cruise = clamp(fish.speed, MIN_SPEED, MAX_SPEED) * spd`, así la variedad
seeded por pez sobrevive y el knob escala todo el cardumen; el giro rápido
de la cámara añade encima `1 + 1.6 * disturbance` y el `surge` seeded de
cada pez, sin tocar rumbo, separación ni contención); `AtlantisSeed`
Int 0..999999 append-last (re-roll de cardumen/wander/burbujas). El clip de
nado se pide POR NOMBRE desde `FISH_POOL[].clips` y rota cada 4-11 s con
semilla por pez (`atlantisBehavior.js`); `InteriorModel.clipName` no cae
nunca al índice 0. `axis`/`roll`/`pitchOff` medidos con renders aislados.
La caja contain-fit de cada pez ES el body: alto `budget * variant.height`,
largo/fondo `budget * FISH_BODY_ASPECT * variant.height`
(`FISH_BODY_ASPECT = 2.4`), así cada especie cae en la misma banda de tamaño
y `AtlantisFishSize` se lee como la altura visible. La contención usa los
extents REALES post-fit del holder, no un body asumido: radio horizontal =
mitad de la diagonal horizontal, más media altura para el clamp vertical,
así cabeza y cola no cruzan una cara y el body queda entre la arena y la
superficie; `atlantisSwim.js`/`atlantisSwimWorld.js` reciben esos
`radius`/`halfHeight` opcionales (un pez en salto conserva su propia y).
Medido en el anidado con `AtlantisFishSize=9` (presupuesto 81 px): largos
visibles 37..238 px, altos 19..85 px, y el peor overflow en vivo es negativo
(nadie asoma). `attack` está vacío en todas: el evento de proximidad queda
implementado pero apagado. Los peces y la flora estática viajan en
`contents/examples/`.

Cada tapa se configura DIRECTA y exclusivamente con sus claves:
`CapTop`/`CapBottom` (Bool) solo encienden cada superficie; cada lado tiene
su contenido (`CapTopContent`/`CapBottomContent`, default Color), colores
(`CapTopColor`/`CapTopColor2` y bottom), gradiente
(`CapTopGradientType`/`CapTopGradientStop`), imagen
(`CapTopImage`/`CapTopImageFit`, solo local) y opacidad
(`CapTopOpacity`/`CapBottomOpacity`, Int 0-100). No hay claves base
compartidas ni override: los campos del KCM están siempre visibles. Las seis
tablas por lado de `constants.js` (`CapTopContent`, `CapBottomContent`,
`CapTopGradientType`, `CapBottomGradientType`, `CapTopImageFit`,
`CapBottomImageFit`) son las únicas tablas de cap (contrato `check_enums`):
comparten nombres, orden e índices entre lados, así un solo juego de
resolvers (`capContent`, `capGradientType`, `capImageFit`, `capOpacity`,
`capImageSource`) alimenta a ambos. El presupuesto de warning de imagen
rota es por tapa (cada lado apunta a su propia imagen). La silueta del mesh
sigue atada a la geometría del sólido: no hay clave de forma. En el KCM, los
grupos «Top cap»/«Bottom cap» muestran siempre sus campos, y sus combos de
contenido manejan `capTopStack`/`capBottomStack` (3 páginas en orden del
enum: Color/Gradient/Image, contrato stack).

Defaults de instalación (todo modificable desde el KCM): `Floor=true` con
`FloorOpacity=0` (espejo puro, sin tapete), `FloorSize=150`,
`FloorDistance=120`; `Background=Image` con `SkyBox` vacío (`<default/>`) →
el HDRI incluido `contents/backgrounds/default-360.exr`
(`Constants.DEFAULT_PANORAMA_PATH`, resuelto con `Qt.resolvedUrl` en
`ScreenView.qml`; `backgroundMode()` responde Image para lo desconocido, el
default del esquema); `CubeFaceDisplacement=10` (caras separadas 10 px);
`WindowLayering=false` (capas 3D de ventana apagadas de fábrica, sin quads:
el `WindowLayerGap=41` y el velo `WindowLayerPlateOpacity=0.35` solo aplican
si se encienden); `FaceOpacity=1` (caras opacas en reposo),
`FaceRotationOpacity=0.3` y `WindowLayerRotationOpacity=0.3` (mucha
transparencia mientras el cubo gira);
`InteriorSpin=false` (el interior no gira);
`InteriorSource=Atlantis` (la pecera pinta de fábrica; con 1–2
escritorios el gate de volumen la deja fuera y el interior queda como el
cubo virgen) y `ModelExample=Fox` (el zorro texturizado y animado sigue
disponible en el KCM: `InteriorSource=Model` lo pinta, `ModelExample=None`
vuelve al `ModelFile` manual y `InteriorSource=Off` vacía el interior);
`ModelScale=0.8` (el tamaño de fábrica queda 20 % por debajo del auto-ajuste
puro: el contain-fit sigue gobernando y el multiplicador se aplica encima).
El acuario completo va de fábrica:
`AtlantisFishOn/WaterOn/SeabedOn/BubblesOn=true` (no existe `AtlantisFloraOn`:
la flora estática va con el mismo `AtlantisSeabedOn`); los bools de Atlantis
resuelven null como true (`!== false`), igual que `CursorScreenOnly` y
`WindowLayering`; el gate de volumen sigue apagándolo con 1–2 escritorios.

## Licencia

Código, configuración, docs, capturas y texturas procedurales: **CC0-1.0**
(dedicación al dominio público), © Cesar Guzman — uso comercial y
redistribución sin atribución. Los 8 QML/JS derivados del ejemplo QML de KDE
(`main.qml`, `ScreenView.qml`, `DesktopView.qml`, `Cube.qml`,
`CubeFace.qml`, `CubeCameraController.qml`, `HullBackground.qml`,
`constants.js`) conservan el copyright de Vlad Zahorodnii y siguen en
CC0-1.0 (KDE publicó ese ejemplo como CC0 y luego MIT; el grant CC0 es
irrevocable). Los assets externos conservan su licencia (CC0-1.0 o CC BY 4.0)
y su atribución viaja en `REUSE.toml`, `docs/ATTRIBUTIONS.md` y los créditos
de los README; `metadata.json` declara `CC0-1.0 AND CC-BY-4.0`.

## Verificación

`scripts/verify.sh` (exit 0 = verde) ejecuta 12 checks:

1. **qmllint** — cualquier `Error:` o exit≠0 falla. Warnings solo en las
   categorías admitidas
   `ALLOWED='import unused-imports id-shadows-member property-override unresolved-type'`.
   `unqualified` NO se admite: cada delegate corre bajo
   `pragma ComponentBehavior: Bound` con los ids externos cualificados, así
   que un nuevo lookup implícito de contexto (el diagnóstico más ruidoso del
   LSP) falla la batería. `missing-property`/`incompatible-type` tampoco: el
   ruido de runtime (delegates dinámicos, sólidos Node-typed, singletons de
   KWin, splat scalar→vector3d) se silencia con `qmllint disable` en el sitio
   o por fichero, así que un nuevo unknown-property falla la batería.
2. **qmlformat** — el árbol debe estar formateado (IndentWidth=2,
   `.qmlformat.ini`). `--fix` lo aplica.
3. **xmllint** `config.ui` y `main.xml`.
4. **metadata.json** JSON válido.
5. **check-schema.py** — el contrato de arriba, incluido que cada `<entry>`
   viva dentro de un `<group>`.
5b. **hunt-free-vars.py** — análisis estático de los cuerpos JS de
   `package/contents/ui/*.qml` y `*.js`: un identificador libre o un
   `const`/`let` leído antes de su declaración en la misma función.
   qmllint no modela el ámbito local de JS y la suite no ejecuta QML, así que
   ambos casos SOLO fallan en runtime (ReferenceError) y dejan la escena en su
   estado inicial con la batería en verde. El script corre sus tres casos
   (`--self-test`) antes de mirar el árbol.
6. **bash -n** `scripts/kwin-nested-test.sh`.
7. **store-only** — `package/` solo QML/JS/XML/UI/JSON, salvo
   `contents/locale/**/*.mo`, los assets binarios (jpg/png/exr) bajo
   `contents/backgrounds/` y los modelos de ejemplo
   (glb/gltf/obj/bin/mtl/png) bajo `contents/examples/`; nada más.
   `7b` exige que viajen el panorama por defecto y cada `EXAMPLE_PATHS` de
   `constants.js`; `7c` que viajen los assets del acuario y la bola de nieve
   (cada `FISH_POOL[].path`, `GRASS_PATHS`/`ROCK_PATHS`/`CORAL_PATHS` de
   `atlantisFlora.js`, las texturas de agua/suelo y cada ruta de
   `CHRISTMAS_PROPS` en `christmasConstants.js`).
8. **tests** — `qmltestrunner -input tests/ -import /usr/lib/qt6/qml`.
9. **i18n** — los 6 `.mo` presentes, `msgfmt --check` sobre cada
   `po/<lang>.po` y catálogo COMPLETO (0 fuzzy, 0 untranslated vía
   `msgfmt --statistics`; las entradas obsoletas `#~` no cuentan). Además
   regenera un pot fresco (`scripts/i18n.py extract --output FILE`) y corre
   `msgcmp` por locale: un po que nunca pasó `msgmerge` tras un cambio de
   string falla aunque `msgfmt` reporte 0 untranslated.
9b. **modelBytes.js** — `scripts/gen-model-bytes.py` lo regenera y se
    compara: si el árbol cambia un `.glb`, el fichero queda viejo y la
    batería falla. Las mismas dos reglas que los `.mo` (se genera, no se
    edita).
10. **REUSE** — `reuse lint` (o `uvx reuse`): todos los ficheros con
    copyright y licencia y sin licencias sin usar. Las anotaciones viven en
    `REUSE.toml`.

Uso:

```sh
scripts/verify.sh            # batería completa
scripts/verify.sh --fix      # aplica qmlformat
```

Rutas de Qt sobrescribibles con `QT6_BIN` (default `/usr/lib/qt6/bin`) y
`QML_IMPORT` (default `/usr/lib/qt6/qml`).

### Regresiones de runtime ya vistas (y su guarda)

Cinco formas de romper la escena sin que la batería se entere, todas
ocurridas, todas con la suite en verde:

| Forma | Síntoma | Guarda |
|---|---|---|
| Identificador libre en un cuerpo QML (`fish` sin declarar) | `ReferenceError` en cada tick; `step` aborta antes de escribir nodos y TODO queda en el origen | `hunt-free-vars.py` (free) |
| `const` leída antes de su línea (TDZ) en la misma función | El mismo `ReferenceError`, pero solo el primer tick | `hunt-free-vars.py` (tdz) |
| Fallback de extents con el quad del sprite en vez de la altura de la especie | La banda vertical se cierra y la escuela se apila en el centro | `tst_atlantis_swim.qml` + captura |
| Default de tamaño (14 %) por encima de lo que el tanque admite con `FISH_BODY_ASPECT = 2.4` | Los cuerpos no caben, la relajación de solape los apila | tests de defaults + captura |
| Default de enum cambiado sin actualizar los tests (p. ej. `ModelExample`) | 18 tests en rojo: el contrato de fábrica se rompe antes que la escena | la propia suite |

Regla práctica: si tocas un cuerpo JS dentro de un `.qml`, un default o la
contención, `verify.sh` Y una captura del anidado. El journal del compositor
anidado es la fuente de verdad para `ReferenceError`/`TypeError`; se consulta
con `journalctl --user _PID=$(cat /tmp/kube-effect-nested-$UID/nested.pid)`.

## i18n

Fuente: inglés en `config.ui` + strings QML vía `i18nd`/`i18ndc`. Dominio
`kwin_effect_kube_effect`; 6 idiomas: `es fr zh_CN ja de pt_BR`.

```sh
python3 scripts/i18n.py extract   # regenera po/messages.pot (config.ui + i18nd)
python3 scripts/i18n.py build     # compila po/*.po → .mo (msgfmt --check)
```

Flujo: editar strings → `extract` → `msgmerge` sobre `po/*.po` → `build`
→ `verify.sh`. Los `.mo` se regeneran con `build`; no se editan a mano.
`verify.sh` exige los 6 `.mo` presentes, `msgfmt --check` y catálogo completo
(0 fuzzy, 0 untranslated) en cada `.po`.

## Tests

9 archivos `tests/tst_*.qml`, 27 funciones `test_*`, 61 ejecuciones: solo
matemática y lógica real (normales y esquinas del sólido, contención y saltos,
separación de 40 peces, parseo/muestreo glTF, arcos y tapas, profundidad de
capas, contain-fit, bordes y olas). El resto de la suite anterior (constantes,
defaults, tablas de enums, duplicados) se borró: el contrato de esquema ya lo
valida `check-schema.py`. `tst_aquarium_soak.qml` corre 60 s con las paredes
reales del acuario de fábrica y exige, en CADA tick, posición finita y cuerpo
dentro del tanque (radio y altura, saltos incluidos); su segundo caso exige
que el cardumen visite los cuatro cuadrantes y que ningún pez se quede más de
10 s dentro de un disco de 16 px. Sus otros dos casos son POR PEZ: cada uno de
los 7 peces debe visitar los cuatro cuadrantes (>2 % de las muestras), nadar
más de 3 apotemas y no quedarse parado, y la escuela no puede girar en
lockstep (menos del 2 % de los ticks con más del 70 % girando hacia el mismo
lado y nunca todos con el mismo rumbo). Es el test que caza «no hay pez», «el
pez se sale», «el cardumen aparcado» y «cada pez en su sector».

**Alcance real (leerlo antes de confiar en el verde):** la suite importa solo
los `.js` puros de `package/`; NO ejecuta ningún componente QML, ni la
escena, ni un delegate, ni una escritura de nodo, ni un Timer, ni el API de
KWin. Un `ReferenceError` dentro de una función QML, un binding roto, un
`Repeater3D` con modelo vacío o un delegate que nunca se registra pasan la
suite sin una sola línea roja: es exactamente lo que ocurrió en el 0.1
enviado, con los 7 peces congelados en el origen y 399 tests en verde. Por
eso el verde de los tests NO sustituye a `hunt-free-vars.py` (estático) ni a
la verificación en el anidado con el journal del compositor, y ningún cambio
que toque el render se commitea sin la prueba visual del usuario.

Cubre
resolvers defensivos de `constants.js` (incluidos los de cap —contenido,
gradiente, fit, opacidad y fuente local—, que alimentan ambos lados),
defaults de instalación y filtro local de la fuente de fondo
(`tst_defaults.qml`), parser de bordes y mapeo 0-based (`edges.js`), LOD y
rectas de capas (`layerGeometry.js`), arcos cilíndricos y tapas
(`arcGeometry.js`, `capGeometry.js`), parseo .glb, muestreo de clips con
buffers sintéticos y resolución por nombre (`gltfAnimation.js`), contain-fit
del modelo (`interiorGeometry.js`), cámara y ejemplos incluidos (resolver
`ModelExample`, tabla `examplePath` y composición override/fallback,
`tst_examples.qml`), y el acuario Atlantis: resolvers, gate de volumen,
mapa del knob de velocidad y aspect del body (`tst_atlantis_resolvers.qml`),
Boids con rejilla de vecinos, contención por semiplanos/radio/media-altura,
escala de velocidad por distancia y el caso de 40 peces sin solapes
(`tst_atlantis_swim.qml`), horario de clips y ataque ocasional
(`tst_atlantis_behavior.qml`), plan estático de flora/rocas/corales
(`tst_atlantis_flora.qml`), mapeo de dos huesos con un .glb sintético
(`tst_gltf_mapping.qml`), huella del sólido —esquinas, muestreo uniforme
en área y predicados de contención (`tst_atlantis_geometry.qml`) y el
disturbio por giro, el `surge` seeded y el descanso endurecido
(`tst_atlantis_disturbance.qml`). No cubre
funciones que requieren `effect`, escena o capturas de KWin, y por diseño no
puede: eso lo cubren `scripts/hunt-free-vars.py`, el arnés anidado y la
prueba visual.

```sh
/usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml
```

## Arnés anidado

`scripts/kwin-nested-test.sh` abre un KWin anidado (ventana 1600x900) como
instalación limpia: kwinrc de fábrica, 3 escritorios virtuales (`KUBE_NESTED_DESKTOPS`
lo cambia; el mínimo que el acuario Atlantis exige, >=3), una app por
cara (`konsole dolphin kate`), plasmashell con panel. El wallpaper es el del
sistema o `KUBE_NESTED_WALLPAPER=ruta`. Aislamiento total (bus D-Bus propio, XDG_CONFIG_HOME y
XDG_DATA_HOME temporales, socket Wayland propio, árbol `kube-effect-nested-$UID`
en `${TMPDIR:-/tmp}`). Meta+C no llega (el host se lo queda): el arnés
registra su propio atajo (por defecto `Meta+Shift+C`; `KUBE_NESTED_SHORTCUT`
lo cambia).

Además:
- comprueba que el efecto CARGÓ (`isEffectLoaded`) y, si no, imprime el
  error real del journal del compositor anidado (no se adivina);
- aísla `XDG_CACHE_HOME`/`XDG_STATE_HOME` dentro del árbol y pone
  `QML_DISABLE_DISK_CACHE=1`: el anidado nunca ejecuta QML viejo;
- NO fuerza bordes de pantalla: el puntero anidado arranca en la esquina
  superior-izquierda, un borde se dispararía solo; el atajo es la vía de
  activación;
- `QT_LOGGING_RULES` por defecto `kwin*=true` a propósito: `*=true` enciende
  también `qt.qml.*` y ahoga el anidado con miles de líneas/s.

La sección `[Effect-kube-effect]` NO se hereda del host por defecto: el
anidado arranca con los defaults de instalación del esquema
(`KUBE_NESTED_INHERIT_EFFECT_SECTION=1` la hereda, el comportamiento
antiguo).

Flags: `--no-plasma`, `--no-apps`, `--all`, `--no-follow`,
`KUBE_NESTED_WALLPAPER`, `--help`. Env útiles:
`KUBE_NESTED_CONFIG=clean|host`, `KUBE_NESTED_APPS`,
`KUBE_NESTED_LOG_RULES`, `KUBE_NESTED_INHERIT_EFFECT_SECTION=1`,
`KUBE_NESTED_WAYLAND_DEBUG=1`, `KUBE_NESTED_KEEP_EFFECTS`,
`KUBE_NESTED_WALLPAPER=test|system`. No toma capturas: las pruebas las hace
el usuario en esa ventana. `--no-follow` sale dejándolo vivo (se para con el
`kill` que imprime).

## Stub de lint

`tools/kwin-stub/` modela `org.kde.kwin` (qmldir + qmltypes) SOLO con los
miembros que usa el efecto: KWin enlaza ese módulo dentro de `kwin_wayland`
(`ecm_add_qml_module QT_NO_PLUGIN`), sin qmldir en disco, y qmllint/qmlls no
pueden resolver `import org.kde.kwin`. No viaja en `package/` (la regla
store-only lo cubre); `verify.sh` lo pasa con `-I tools/kwin-stub` y
`.qmlls.ini` lo declara en `importPaths`. Si añades tipos/miembros nuevos
del API de KWin, amplía aquí la lista (revision = major*256+minor).

## Sonar

Gate local en `http://localhost:9000` (instancia compartida),
`sonar-project.properties` con `sonar.sources=package,scripts` y
`sonar.text.inclusions` (QML/JS/JSON/XML/Sh se revisan como texto: secretos).

```sh
SONAR_TOKEN=$(<.sonar-token) sonar-scanner \
  -Dsonar.projectVersion=$(jq -r '.KPlugin.Version' package/metadata.json)
```

`.sonar-token` y `.sonar-admin-pass` están gitignored; nunca imprimas el
token.

## Build & release

Nada que compilar: el artefacto es `package/` y `scripts/build-release.sh` lo
empaqueta en `dist/kube-effect-<version>.tar.gz` (una carpeta de primer nivel con
el Id del paquete, `metadata.json` + `contents/` dentro, la convención de la
KDE Store; ejecutarlo tras `verify.sh`; imprime entradas, tamaño y sha256).
CI en `.github/workflows/`:

- `verify.yml` — rama `dev` y PRs a `main`/`dev`: instala el stack Qt en un
  contenedor archlinux y corre `scripts/verify.sh`. No publica nada.
- `release.yml` — SOLO push a `main`: `verify.sh` → `build-release.sh` →
  `softprops/action-gh-release@v2` adjunta el tarball a la release
  `v<Version>` (nombre «Kube Effect <Version>», body con la vía de
  instalación).

## Pitfalls conocidos

- **Un error JS en un cuerpo QML congela la escena en silencio**: QML
  registra `ReferenceError` en el journal y sigue; el resto de la función no
  corre (sin escrituras de nodo, sin poses), así que la escena se queda en su
  estado inicial. qmllint no lo ve y la suite tampoco: `hunt-free-vars.py` es
  el gate estático y el journal del anidado la prueba runtime.
- **KWin cachea el QML del efecto por proceso compositor**: tras cambiar QML
  hay que reiniciar el anidado (o KWin); descargar y recargar el efecto no
  basta, el `main.qml` cacheado se queda (bug #514131).
- **Reinstalar el paquete NO carga el efecto**: KWin enumera los efectos al
  arrancar; si se reinstala con `kpackagetool6 --upgrade` después, el
  compositor en marcha no lo ve y `reconfigure` no lo añade (el atajo
  responde pero no pasa nada, sin errores en el journal). Cárgalo en caliente:
  `qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect kube-effect`
  y comprueba con `isEffectLoaded`.
- **assimp**: `qt6-quick3d` lo declara como dependencia OPCIONAL y sin él
  Qt rechaza TODO .glb (`RuntimeLoader` -> `Unsupported`) y el interior
  queda vacío. No basta el módulo Qt: Arch `sudo pacman -S assimp`,
  Fedora `sudo dnf install assimp`, Debian/Ubuntu `sudo apt install
  libassimp5`, openSUSE `sudo zypper install libassimp5`. `verify.sh` avisa si falta y
  `InteriorModel` nombra la causa en el journal.
- **Degradación QtQuick3D**: ProceduralMesh exige Qt 6.6+ (sin él, caras
  planas); TorusGeometry Qt 6.9+ (sin él, cubo built-in); RuntimeLoader para
  .glb/.gltf/.obj; APIs per-screen de KWin desde 6.7 con fallback a
  `Workspace.currentDesktop` para 6.0–6.6.
- **Categorías qmllint**: solo las de `ALLOWED`; el resto falla. Silenciar
  ruido de runtime con `qmllint disable` en el sitio, nunca añadiendo la
  categoría a `ALLOWED`.
- **Gate de lectura XHR**: los modelos INCLUIDOS no lo necesitan: sus clips
  viajan en base64 en `modelBytes.js` (solo canales de animación: 3,63 MB de
  glb -> 0,52 MB, 0,69 MB en base64) y `InteriorModel.startRead` los usa sin
  XHR. Un modelo del USUARIO sí lee el .glb con XMLHttpRequest a file://,
  bloqueado salvo
  `QML_XHR_ALLOW_FILE_READ=1` en el entorno del proceso (KWin no lo pone y
  QML no puede; un KPackage es solo datos, sin hooks de instalación). El KCM
  muestra el comando copiable en *Advanced → Animated models* (`envCommand`). Setup único del usuario:
  `~/.config/environment.d/kube-effect.conf` con esa variable + re-login;
  sin él, modelo estático y warn una vez en el journal. Es una relajación
  opt-in de lectura local para TODO el QML de la sesión.
- **RuntimeLoader vs lectura**: el loader puede alcanzar `Success` ANTES
  de que el `Connections` del holder esté conectado (archivos pequeños ya
  cacheados): `InteriorModel` llama a `runReady()` también desde
  `Component.onCompleted`; sin ese fallback los bytes no se leen y el pez
  queda en su pose REST (que en muchos packs parece "de ataque").
- **glTF de terceros**: meshopt, KTX2 y rotaciones normalizadas a short no
  los lee `gltfAnimation.js` (solo float32); hay que decodificar meshopt,
  pasar KTX2 a PNG y reescribir las animaciones a float (ver la nota de
  `FISH_POOL`). Un LOD1 como nodo de escena se pinta DUPLICADO: hay que
  quitarlo del `.glb`.
- **Acuario Atlantis**: solo pinta con 3 o más escritorios
  (`atlantisVolumeOk`): la hoja 2D (1–2) no pinta nada aunque la fuente
  quede guardada como Atlantis (paridad virgen).
- **Espejo del acuario**: la copia reflejada NO simula un segundo cardumen —
  su `Aquarium` sigue los transforms del líder (pose estática en los holders,
  una sola simulación Boids, fase exacta).
- **Tick del nado**: reloj único de `Interior` a 62,5 Hz (16 ms) con ≤7 peces
  y 30 Hz (33 ms) con más de 7; por encima de 12 la pasada Boids se integra
  un tick sí y otro no (`swimEvery = fishCount > 12 ? 2 : 1`, ~15 Hz de
  movimiento) mientras los joints glTF siguen a 30 Hz. En LOD 2
  (`detailLevel >= 2`) el tick impar también se salta el bucle de clips
  ENTERO (antes del bucle), así no paga joints. El dt se mide por tick, así
  la velocidad px/s es constante. Solo el líder con peces vivos, efecto
  visible (`sceneActive`) y pantalla dibujada corre el reloj.
- **`.mo`**: se regeneran con `i18n.py build`; no editarlas a mano.
- **Requisitos**: KWin/Plasma 6.0+ (6.6+ recomendado por bug 485927),
  módulo `qt6-quick3d`. Sin restricción por GPU: el vídeo 360 en el casco y
  en el SkyBox funciona en NVIDIA Wayland (se comprobó que la sospecha de un
  fallo de driver era un falso positivo).
