# Análisis del acuario Atlantis — kube-effect

- Fecha: 2026-12-05. Análisis READ-ONLY (ningún fichero de código tocado; este informe es el único artefacto).
- Alcance: `package/contents/ui/` (escena, acuario, espejo, geometría), `main.xml`, `config.ui`, `scripts/`, `tests/`, `po/`, assets de `contents/examples/` y `contents/backgrounds/`.
- Método: lectura directa con líneas citadas; parseo real de los `.glb` (nodos/mallas/materiales/canales medidos, no estimados); `context7 /qt/qtquick3d` devolvió solo CMake de tests (no concluyente, ver §10).
- Requisito nuevo del usuario incorporado en §4: **Atlantis solo pinta con más de 3 escritorios (`faceCount > 3`, no hoja 2D)**. Con 1–2 (hoja) o 3 (triángulo) no pinta nada; el cilindro también requiere >3.

## 0. Resumen ejecutivo

- La CÁMARA orbita; el sólido está quieto (`Interior.qml:16-19`, `CubeCameraController.qml:128-134`). Los nodos de peces/flora/burbujas se re-parentan al sólido (`Aquarium.qml:112`, `AtlantisFlora.qml:75`, `AtlantisBubbles.qml:66`); agua y suelo marino NO (cuelgan del nodo `Interior`).
- Bug crítico de espejo: los nodos del `Interior` copia también se re-parentan al sólido REAL (`FloorMirror.qml:244` → `Cube.qml:263`), fuera del flip `(1,-1,1)`: con el suelo activo hay un cardumen duplicado DENTRO del cubo, derecho, y ningún reflejo de peces bajo el suelo (§6, B1).
- Bug de animación: `swimClip: 1` (`Aquarium.qml:62`) pero en los `.glb` incluidos el clip `Swim` es el índice 0: clownfish reproduce `Idle`, reef-fish `Dart`, seahorse queda estático (índice fuera de rango) (§2, B2).
- Bug de mallas: `solid.faceSides` NO existe en `Cube.qml`; agua y suelo marino lo leen (`AtlantisWater.qml:40`, `AtlantisSeabed.qml:32`) → rama polígono siempre vacía. Además `AtlantisSeabed.qml` usa `Constants.CYLINDER_SEGMENTS` sin importar `constants.js` → rama cilindro rota (§3, B3/B4).
- Contención rectangular `halfX = halfZ = W/2` (`Aquarium.qml:93-94,165-166`) ignorando apotema/radio: con N=3 o tambor de 3 slots los peces atraviesan las caras; la banda Y es fija ±80 px e ignora la superficie del agua (§3, B5).
- Coste dominante: cada pez es un `InteriorModel` completo (RuntimeLoader + XHR + parseo + Timer 16 ms propio). Con el espejo por defecto activo todo se duplica: ~12 holders, ~4,5 MiB de lecturas por activación y pantalla, ~90 draw calls extra (§2).
- Dos knobs muertos: `AtlantisSeed` (sin entry en el esquema, siempre 0) y `AtlantisGlassOn` (cableado hasta `Interior.qml:133`, ningún consumidor) (§8, B6/B7).
- Sin gate por nº de escritorios hoy: `atlantisActive` solo mira la fuente (`Interior.qml:119`). El gate >3 propuesto en §4 es barato, puro y testeable offscreen.

## 1. Arquitectura: quién rota y quién cuelga de quién

- Rotación: `CubeCameraController.updateCamera()` posiciona/orienta la cámara desde `radius`/`rotation` (`CubeCameraController.qml:128-134`); el `Node` raíz de `Cube.qml` no tiene binding de rotación. Comentario contrato: "the solid stands still in this scene, the CAMERA is what turns" (`Interior.qml:16-19`).
- Caras: `Repeater3D` sobre `VirtualDesktopModel`, cada `CubeFace` con `eulerRotation.y = faceAzimuth(index)` y posición `RotY(α)·(0,0,faceDistance)` (`Cube.qml:396-453`, azimut `:119-121`).
- Interior: un `Node` hijo del cubo con `position = placement` (anclas + offsets + `interiorZ`, marco View/Fixed) (`Interior.qml:228,239-250`). Dentro: `Aquarium`, `AtlantisWater`, `AtlantisSeabed`, `AtlantisFlora`, `AtlantisBubbles` (`Interior.qml:440-482`) y el `atlantisTimer` (`:485-492`).
- Re-parenting: cada pez/coral/burbuja crea un `Node` y le asigna `node.parent = solid` (escena), separándolo del subtree de `Interior` (`Aquarium.qml:111-115`, `AtlantisFlora.qml:74-75`, `AtlantisBubbles.qml:65-66`). El holder `InteriorModel` cuelga su pivote vía `sceneParent` (`InteriorModel.qml:36,505-525`).

Consecuencias del re-parenting:

- El acuario gira correctamente con el cubo en el sentido escénico: el cubo nunca rota, la cámara sí; los nodos hijo del sólido quedan en ejes del sólido y la órbita los muestra girar. No hay doble rotación.
- `InteriorAnchorX/Y`, `InteriorOffset*`, `InteriorFrame` (View/Fixed) e `InteriorSide` NO afectan a peces/flora/burbujas (escaparon del nodo `Interior`), pero SÍ desplazan agua y suelo marino (hijos del nodo, `placement` `Interior.qml:228,239-250`). Con anclas/offsets no nulos las láminas se desincronizan del cardumen. Con `InteriorFrame=View` las láminas montan la rotación de cámara (`:240-241`) y los peces no.
- Hoja 2D (1–2 escritorios): no hay volumen; `interiorZ` manda el objeto a ±2·pad (`constants.js:850-854`), las caras están en ±`sheetGap` (`Cube.qml:74,440-442`). La caja de nado ±0.45·W/2 en Z deja peces flotando alrededor de la tarjeta plana. El gate >3 (§4) elimina este caso por diseño.
- Cilindro: el tambor comparte azimuts y `faceDistance = R` (`Cube.qml:82,87`); los nodos hijo del sólido siguen siendo válidos, pero la contención debe ser radial (§3). El tambor de 3 slots (1–2 escritorios, `geometryCount=3`, `isSheet=false` por `cylinderActive`, `Cube.qml:49,58,158`) queda excluido por el gate >3.
- Riesgo de colocación para fuente Atlantis: `placement` usa `objHalfX/Y/Z` del modelo/preset/imagen, que para Atlantis valen 0 (`Interior.qml:210-218`, `modelLoaderItem` null) → con anclas Center el nodo queda centrado; cualquier otra ancla mueve solo las láminas. Recomendación: para Atlantis ignorar anclas/offsets/frame/side (identidad) y documentarlo, o aplicar el mismo `placement` a los nodos re-parentados.

## 2. Hotspots de rendimiento (cuantificados)

Datos medidos de los `.glb` (parseo del chunk JSON):

| Fichero | Tamaño | Nodos | Mallas | Materiales | Clips (canales) |
|---|---|---|---|---|---|
| clownfish.glb | 385,5 KiB | 5 | 5 | 7 | Swim:5, Idle:5 |
| reef-fish.glb | 199,9 KiB | 4 | 4 | 5 | Swim:5, Dart:5 |
| seahorse.glb | 158,3 KiB | 3 | 3 | 4 | Swim:4 |
| coral-reef.glb | 745,2 KiB | 6 | 6 | 8 | Sway:5 |
| lettuce-coral.glb | 57,2 KiB | 8 | 7 | 1 | (sin clips) |

Sin skins/joints: la animación es TRS de nodo (5 canales por clip), no esquelética. `swimClip=1` (`Aquarium.qml:62`) reproduce Idle/Dart y deja estático al seahorse; `clipNames()` ya existe (`gltfAnimation.js:152`) para resolver "Swim" por nombre.

Costes por activación y pantalla (defectos: `Floor=true`, `FloorReflectInterior=true`, `strength=0.25` con IOR 1.5 — `constants.js:911-917`; n=3 peces, flora y burbujas ON):

| Recurso | Cantidad | Cita |
|---|---|---|
| Holders InteriorModel (peces+flora, real+espejo) | 12 (6+6) | `Aquarium.qml:103-130`, `AtlantisFlora.qml:67-95`, `FloorMirror.qml:242-283` |
| RuntimeLoader + XHR + parseGlb | 12 lecturas ≈ 4,48 MiB (2×2291,3 KiB), 12 parseos | `InteriorModel.qml:152-153,175-224`; cap 64 MiB `gltfAnimation.js:29` |
| Timer 16 ms de nado (atlantisTimer) | 2 × 62,5 = 125 ticks/s; corre aunque fishOn=false y en pantallas ocultas | `Interior.qml:485-492`, `Aquarium.qml:162`, `ScreenView.qml:98-99` |
| Timer 16 ms del player glTF (animTimer) | 8 activos con el clip actual (4 por Interior; seahorse y lettuce estáticos) → 500 ticks/s, 2500 escrituras TRS/s; con Swim correcto: 10 timers, 3125 escrituras/s | `InteriorModel.qml:479-487,455-469` |
| Boids O(n²) | 2 cardúmenes × n(n−1)=6 pares/tick → 750 pares/s; ~2250 Qt.vector3d/s (GC churn) | `atlantisSwim.js:10,147-168,220`; `Aquarium.qml:175-192` |
| Burbujas | 24 esferas, 24 materiales SIN compartir, 48 NumberAnimation (rise+wobble), 120 QObjects dinámicos | `AtlantisBubbles.qml:52,64-95` (5 createQmlObject por burbuja) |
| Nodos escena re-parentados al cubo | 2×(3 peces+3 corales+12 burbujas) = 36 | `Aquarium.qml:112`, `AtlantisFlora.qml:75`, `AtlantisBubbles.qml:66` |
| Draw calls extra vs cubo virgen | ≈90 (2×(12 mallas pez + 19 flora + 12 burbujas + 2 láminas)) | contadores GLB de arriba; materiales por instancia `InteriorModel.qml:402-405` |
| Creación/destrucción | initFish/clearFish e initBubbles/clearBubbles destruyen y recrean TODO en cada toggle/reinit; sin pool | `Aquarium.qml:88-157`, `AtlantisBubbles.qml:50-105`, `AtlantisFlora.qml:54-112` |

- El gate XHR (`QML_XHR_ALLOW_FILE_READ=1`) es por proceso; sin él cada holder avisa una vez por activación y el pez queda estático (`InteriorModel.qml:169-174,236-241`). KWin recrea la vista en cada activación (`InteriorModel.qml:90-92`): lecturas y parseos se pagan POR ACTIVACIÓN, no hay caché entre activaciones.
- lettuce-coral no tiene clips → `warnStatic` "no animation clips" por holder y activación (×2 con espejo) (`InteriorModel.qml:220-221`, `AtlantisFlora.qml:38,89`).
- Escalado a n=6 (máximo actual, `main.xml:674`, `atlantisSwim.js:17`): 18 holders, ~5,9 MiB XHR, 60 pares/tick. A n=24 (propuesto): 54 holders, ~14,9 MiB XHR por activación, 1104 pares/tick (69k/s), ~16k escrituras TRS/s y ~266 draw calls extra: inviable sin el espejo barato (§6) y sin vecindad acotada. El O(n²) en JS es lo de menos; el coste real son holders, lecturas, timers y draw calls.
- Multi-pantalla: un `ScreenView` por output (`main.qml:30-38`); `drawOnThisScreen` solo apaga el render (`ScreenView.qml:98-99`), los Timers del acuario siguen corriendo en pantallas ocultas.

## 3. Contención geométrica: rectángulo vs N-gono/cilindro

Convención real de geometría (citas):

- `faceCount` = count bruto del Repeater3D, 0..2 mid-sync (`Cube.qml:52`); `geometryCount = max(3, faceCount)` (piso de slots para tick/R/tapas, `:49`); `isSheet = faceCount < 3 && !cylinderActive` (`:58`); `angleTick` = 360/geometryCount (hoja: 180/360 fijo, `:62`).
- `faceDistance` (apotema) = `0.5·W/tan(angleTick·π/360) + faceDisplacement` en polígono; `R` en tambor; `sheetGap` en hoja (`Cube.qml:87`). `cylinderRadius = N·(W+g)/(2π)`, g≥0 (`Cube.qml:82`, `constants.js:486-495`).
- `faceAzimuth(index) = angleTick·index` (`Cube.qml:119-121`); cara k colocada en `RotY(α_k)·(0,0,faceDistance)` con +z local hacia FUERA (`Cube.qml:439-450`, `layerGeometry.js:14`). Normal exterior de la cara k en ejes del sólido: `n_k = (sin α_k, 0, cos α_k)`.
- Tapas: `CapMesh.sides = solid.geometryCount`, apotema = `faceDistance`, ancho = `faceSize.width` (`CapsPair.qml:96`, `CapMesh.qml:36-51`). `capPolygonGeometry` (`capGeometry.js:74-109`): caras pegadas → N-gono inscrito, rho = a/cos(π/n), vértices en α = step·(k+0.5); caras separadas → 2n esquinas reales, rho = hypot(a, w/2), α = step·k ± betaFace. Invariante: `dot(v, n_k) ≤ a` (`capGeometry.js:69-71`). Coordenadas: x = rho·sin α, z = rho·cos α (`:40-41`) — misma convención que las caras. Cilindro: `capDiscGeometry(R, 64, H/2)` (`:117-136`, `constants.js:480`).
- Agua y suelo reutilizan esa silueta (`AtlantisWater.qml:40`, `AtlantisSeabed.qml:32`) pero leen `solid.faceSides`, que NO existe en `Cube.qml` (solo `geometryCount`): `Number(undefined)=NaN` → guarda de degenerados → arrays vacíos (`capGeometry.js:79`) → en polígono no pintan nada (B3). `AtlantisSeabed.qml` además no importa `constants.js` (imports `:12-16`) y usa `Constants.CYLINDER_SEGMENTS` en la rama cilindro → ReferenceError (B4). `qmllint` no lo caza: `missing-property` silenciado por fichero y `unqualified` está en ALLOWED (`verify.sh:15`).

Contención actual (incorrecta para el sólido):

- Caja de nado: `halfX = halfZ = solid.faceSize.width/2` (`Aquarium.qml:93-94,165-166`), no apotema ni radio. `Interior.qml:176` sí usa la convención correcta (`isSheet ? W/2 : cylinderActive ? cylinderRadius : faceDistance`) — el acuario no la hereda.
- N=3: a = 0.5W/tan(60°) ≈ 0.2887W. La caja llega a 0.5W por eje (1,73× la apotema) y 0.707W en esquina (2,45×): los peces atraviesan las caras. N=4 con displacement 0: a = 0.5W, justo. N≥5: a > 0.5W, caja conservadora por eje pero las esquinas del rectángulo siguen fuera del polígono para N=4 cilindro (R=0.637W < 0.707W). Tambor 3 slots: R ≈ 0.477W < 0.5W → escape también por eje.
- `wallAvoidance` es rectangular: `min(1−|x|/hx, 1−|z|/hz)` y empuje por signo de x/z (`atlantisSwim.js:110-126`); clamp final rectangular ±0.9·h (`:217-218`). Nada usa normales de cara ni radio.
- Banda Y fija: `clamp(y, levelY−80, levelY+80)` (`atlantisSwim.js:219`) con `levelY = max(−halfY+80, (−halfY+surfaceY)/2)` (`Aquarium.qml:99-100,168-169`). Ignora `surfaceY` en el clamp: con cubos bajos (H≲300 px) los peces nadan POR ENCIMA de la lámina de agua; con cubos altos nunca alcanzan la mitad superior del agua. Los 80 px son absolutos, no escalan con H ni con `waterLevel`.

Fórmula correcta propuesta (lógica pura, sin shaders, dentro de `atlantisSwim.js` + inputs de `Aquarium.qml`):

- Polígono (N-gono convexo): para cada cara k, distancia con signo `d_k = p.x·sin α_k + p.z·cos α_k`. Contención: si `d_k > a − m`, corregir `p ← p − (d_k − (a − m))·n_k` (una pasada basta para penetraciones pequeñas; dos para esquinas). Margen `m = cuerpo/2 + ε` (el cuerpo ya viaja a `step`, `atlantisSwim.js:131,138`). Equivalente radial: `r_max(θ) = (a − m)/cos(θ − α_cara_más_cercana)` con θ = atan2(p.x, p.z) (convención sin/cos de `capGeometry.js:40-41`); clamp del radio a `r_max`.
- Cilindro: `ρ = hypot(p.x, p.z)`; si `ρ > R − m`, escalar el plano XZ por `(R − m)/ρ`.
- `wallAvoidance` con la misma métrica: distancia normalizada a la pared más cercana `min_k (a − d_k)/a` (polígono) o `(R − ρ)/R` (cilindro); empuje a lo largo de la normal de esa cara (o radial), no por signo de x/z.
- Banda Y: `[−halfY + margenSuelo, surfaceY − margenSuperficie]` con `surfaceY = −halfY + (waterLevel/100)·2·halfY` (ya calculado en `Aquarium.qml:99,168`); márgenes proporcionales a H o al cuerpo, nunca 80 px fijos.
- Inputs: `walls = { apothem: solid.faceDistance, sides: solid.geometryCount, angleTick, cylinderActive, radius: solid.cylinderRadius }` — SOLO LECTURA (loop guard: el interior nunca alimenta `faceDistance/viewRadius/sheetGap`, `Interior.qml:24-25`, `Cube.qml:186-189`). Degenerados (a≤0 por displacement negativo, sides<3, mid-sync): respuesta defensiva congelar/centrar, el patrón `finiteOr` (`layerGeometry.js:30-39`).
- Con displacement>0 hay huecos entre caras (look virgen): el clamp por semiplanos mantiene los peces dentro de los planos de cara; los huecos son visuales, no fugas de contención.

## 4. Gate obligatorio: Atlantis solo con faceCount > 3 (requisito nuevo del usuario)

Estado actual: NO hay gate. `atlantisActive = sourceResolved === Constants.InteriorSource.Atlantis` (`Interior.qml:119`) con cualquier nº de escritorios; hoja y triángulo pintan (mal, §1/§3).

Convención `faceCount`/`geometryCount`/`isSheet` de `Cube.qml`:

| Propiedad | Línea | Semántica |
|---|---|---|
| `faceCount` | `Cube.qml:52` | Count bruto de `faceRepeater` (= nº de escritorios); 0..2 mid-sync; las caras nunca ramifican LOD con él |
| `geometryCount` | `Cube.qml:49` | `max(3, faceCount)`: piso de 3 slots para `angleTick`, R del tambor y tapas (`CapsPair.qml:96`) |
| `isSheet` | `Cube.qml:58` | `faceCount < 3 && !cylinderActive`: hoja plana (1–2 escritorios en polígono, o fallback sin malla de arco) |
| `cylinderActive` | `Cube.qml:158` | `isCylinder && cylinderMesh !== null`: tambor real (incluye 3 slots con 1–2 escritorios) |
| `angleTick` | `Cube.qml:62` | 360/geometryCount; hoja: 180 (2 caras) o 360 (1) |

Diseño del gate (propuesta, sin editar código):

- Helper PURO en `atlantisConstants.js` (92 líneas, holgado; `constants.js` está en 998/1000 y el comentario de split `atlantisConstants.js:8-9` lo reserva para esto): `atlantisVolumeOk(faceCount, isSheet)` → `true` solo si `!isSheet` y `faceCount` finito y `> 3`. Coerción defensiva `finiteOr`/`Number` (patrón `atlantisConstants.js:19-28`): basura/null/undefined → `false` (no pinta). Mid-sync `faceCount=0` → `false`; al sincronizar, el binding re-evalúa solo (readonly ligado a `faceRepeater.count`).
- Punto de gate ÚNICO: `Interior.qml:119` → `atlantisActive = sourceResolved === Atlantis && Atlantis.atlantisVolumeOk(solid.faceCount, solid.isSheet)`. `solid` es Node-typed: `qmllint disable missing-property` en el sitio (el fichero ya lo lleva, `:33-35`; `solid.isSheet` ya se lee en `:176,244`).
- Todo lo demás hereda el gate sin tocar nada: `interiorActive` (`:120`), `visible` (`:253`), `Aquarium.active` (`:448` → `clearFish` `Aquarium.qml:70-76`), `waterOn/seabedOn/floraOn/bubblesOn` (`:456,465,472,480` → clear de cada componente), `atlantisTimer.running` (`:488` → 0 ticks), luz (`:281`), `spinAngle` (`:145`). Paridad virgen: con 1–3 escritorios el subtree Atlantis no pinta ni carga nada.
- Cilindro: el gate también exige >3. Tambor de 3 slots (1–2 escritorios): `faceCount` 1–2 → fuera. Tambor N=3: fuera. Tambor N≥4: dentro (R = N(W+g)/2π ≥ 0.637W, `constants.js:486-495`), con contención radial (§3). No basta `!isSheet`: el tambor de 3 slots tiene `isSheet=false` (`Cube.qml:58,158`) y debe caer por `faceCount`.
- Espejo: hereda el gate AUTOMÁTICAMENTE. `interiorMirror.solid = mirror.facesSource` = el mismo cubo (`FloorMirror.qml:244`, `Cube.qml:263`) → mismos `faceCount/isSheet` → mismo `atlantisActive`. El gate existente del reflejo sigue igual: `interiorOn = reflecting && reflectInterior` (`FloorMirror.qml:51-52`), `visible` y `sourceRaw` apagados cuando no refleja (`:245-246`). Cero wiring nuevo.
- `faceCount` vs `geometryCount` para el predicado: con >3 son equivalentes (`geometryCount = max(3, faceCount)`), pero `faceCount` es el contrato honesto (nº real de escritorios, la moneda del LOD `Cube.qml:347`) y el que exige el requisito. Usar `faceCount`.

Por qué hoja 2D y triángulo no admiten pecera:

- Hoja (1–2 escritorios): no hay volumen cerrado. Dos quads paralelos en ±`sheetGap` (≈ max(1, 0.005·viewRadius), `Cube.qml:74,440-442`); la convención de profundidad interior es ±2·pad (`constants.js:850-854`), no un prisma. Las tapas degeneran: `capPolygonGeometry` con sides<3 devuelve arrays vacíos (`capGeometry.js:79`) → agua/suelo no pueden mallar. Un cardumen con caja ±0.45W en Z nada en espacio abierto alrededor de la tarjeta plana, sin paredes que evitar.
- Triángulo (3 escritorios): `angleTick=120` → apotema a ≈ 0.2887W (`Cube.qml:62,87`). El inradius es ~29% del ancho de cara: la caja rectangular actual lo desborda 1,73× por eje y 2,45× en esquina (§3), las esquinas de 60° son el peor caso para el avoidance rectangular, y las constantes fijas en px del Boids (percepción 140, distancia mínima 30, banda Y ±80; `atlantisSwim.js:21-37,219`) no caben de forma estable en ese volumen para tamaños de pantalla típicos. Decisión de diseño del usuario: excluir; el prisma triangular no ofrece pecera utilizable.

Detalles de implementación a respetar:

- KCM: la página 4 «Atlantis» del stack NO se toca (contrato `check_stack_page_order`, `check-schema.py:407-445`; append-last de `InteriorSource`, `main.xml:667`, `constants.js:131-137`). El gate es runtime, sin cambio de esquema. Opcional: un hint «requires more than 3 desktops» en la página → string nuevo → ciclo i18n completo (§7).
- `summary` del DebugHud: hoy Atlantis cae en `"preset:"` (`Interior.qml:256-271`, preset=Off → índice 0 → ""); añadir rama `"atlantis"` (y el gate como campo) es barato y ayuda al diagnóstico.
- Tests: `tests/tst_atlantis_resolvers.qml` (66 líneas, 7 funciones) gana `test_atlantis_volume_ok` data-driven: counts 0,1,2,3,4,6,12 × isSheet true/false × basura/null/strings. Puro, offscreen, sin escena (patrón de la suite).
- Riesgo: bajo. Aditivo, una expresión en `Interior.qml:119`, helper puro con tests. Efecto visible: con ≤3 escritorios la fuente Atlantis deja de pintar (requisito explícito del usuario).

## 5. LOD y fronteras: qué NO tocar al optimizar el acuario

- LOD del cubo (capas de ventana): presupuesto `LAYER_DEPTH_CAP=150` px (`layerGeometry.js:52`), `lodFaces` clamp 0–8 default 1 (`:98-102`), decisión por distancia de índice en anillo `layerWithinLod` (`:158-172`); consumo en `Cube.layerFaceActive` (`Cube.qml:343-348`) con `currentFaceIndex` (`:326-340`) y `faceCount` (`:52`); `WindowLayers.active` (`WindowLayers.qml:39`), `revision` (`:91`), `quadCount` (`:189`), Repeater3D `model: root.active ? windowFilter : 0` (`:254-256`).
- Inmutables (contratos de escena, no del acuario):
  - Orden de ramas de `viewRadius`/`faceDistance`/`sheetGap`: `cylinderActive` PRIMERO o binding loop congelado (`Cube.qml:63-74`). El interior solo LEE geometría, nunca la alimenta (`Interior.qml:24-25`, `Cube.qml:186-189`).
  - `NoCulling` siempre y paint-order por centroides + alphaMode (`Cube.qml:270-274`); caras siempre visibles (`:411-413`).
  - Capturas compartidas: una captura, dos consumidores, cero grabs extra en el espejo (`FloorMirror.qml:7-13`); `capMesh` única compartida (`CapsPair.qml:105`, `FloorMirror.qml:211`).
  - LOD de capas de ventana, `layerDepthOut`, plate/rim/slab: nada de esto se toca desde el acuario.
- Frontera del acuario (lo único optimizable): nodos propios de `Aquarium`/`AtlantisFlora`/`AtlantisBubbles`/`AtlantisWater`/`AtlantisSeabed`, holders `InteriorModel` instanciados por ellos, `atlantisSwim.js`, `atlantisConstants.js`, `atlantisTimer`, y el gate de `Interior.qml:119`. Cualquier ahorro de coste debe quedar DENTRO de la pecera: ni presupuesto de capas, ni geometría del sólido, ni capturas, ni LOD de caras.

## 6. Reflejos: qué copia FloorMirror y opciones baratas

Qué copia hoy (`FloorMirror.qml`):

- Casco: mesh + Texture de captura COMPARTIDA por cara, material Blend propio con alpha = strength×faceOpacity (`:57-96`); velo plate (`:102-123`); quads de ventana gated por `reflectWindows` + LOD de la cara real (`:141-189`).
- Tapas: `capsSource.capMesh` compartida + valores resueltos por lado, opacity×strength (`:205-227`).
- Interior: un SEGUNDO `Interior` completo bajo el flip, alimentado con los raws del original (incluidos los 12 knobs Atlantis, `:271-282`) y `spinCopyAngle` para fase de spin (`:263`); `mirrorStrength` para fade (`:267`). El comentario `:236-241` ya reconoce: el modelo 3D carga dos veces y el .glb animado paga segunda lectura y corre su PROPIO Timer (fase de clip desfasada; solo el spin va phase-locked).

Qué duplica con Atlantis (todo, ×2):

- N holders de pez + 3 de flora: RuntimeLoader, XHR, parseGlb, animTimer 16 ms propios (§2).
- Segundo cardumen Boids completo: `fishState` propio, `atlantisTimer` propio (`Interior.qml:485-492` instanciado también en la copia).
- 12 burbujas más (24 esferas, 48 animaciones), mallas de agua/suelo recalculadas (los arrays de `capGeometry` se regeneran por copia, no se comparten).

Bugs del reflejo Atlantis:

- B1 (crítico): los nodos de peces/flora/burbujas de la COPIA se re-parentan a `mirror.facesSource` = cubo REAL (`FloorMirror.qml:244` → `Aquarium.qml:112`, `AtlantisFlora.qml:75`, `AtlantisBubbles.qml:66`), fuera del nodo espejo con `scale (1,-1,1)` (`:56`). Resultado con defectos (Floor on, reflectInterior on): cardumen duplicado DENTRO del cubo, derecho, nadando independiente; bajo el suelo solo se reflejan agua/suelo (hijos del nodo `Interior` copia). No hay reflejo de peces.
- Fade ausente: `mirrorCopy=false` en los holders del acuario (`Aquarium.qml:129`, `AtlantisFlora.qml:94`) y agua/suelo no leen `mirrorStrength` (`AtlantisWater.qml:66`, `AtlantisSeabed.qml:53-61`): la copia no se atenúa con FloorIOR (strength default 0.25, `constants.js:911-917`).
- Fase independiente: aun corrigiendo B1, cada cardumen simula por separado (mismo seed 0, pero relojes y cargas distintas) → el reflejo no coincide con el original pez a pez.

Opciones baratas (ordenadas por ahorro/esfuerzo):

1. Gate `floorReflectInterior` para Atlantis (o clave nueva `AtlantisReflect`, append-last): coste de duplicación → 0. Trade-off: se pierde el reflejo del acuario. Es la opción más barata y ya existe el selector (`Cube.qml:247`, `ScreenView.qml:322`).
2. Pose estática en el espejo: input nuevo en `InteriorModel` (p.ej. `animate: false`) que salte `startRead` (`:175-198`) y deje `pairs` vacío → sin XHR, sin parseo, sin animTimer (`:485`). Ahorro: ~la mitad de las lecturas y todos los timers de la copia.
3. Compartir `fishState`/transformes: el `Aquarium` copia no simula; enlaza `node.position/eulerRotation` de cada pez al nodo del original (o a `fishState` expuesto por el `Aquarium` real vía `Interior`). Una sola simulación Boids, fase exacta, reflejo geométricamente correcto (requiere B1 resuelto). Combinable con 2: holders estáticos + transformes vivos = reflejo fiel al ~50% del coste.
4. Fade correcto: pasar `mirrorStrength`/`mirrorCopy` a `Aquarium`/`Flora`/`Bubbles`/agua/suelo y multiplicar opacidades (patrón de materiales Blend propios del espejo, `FloorMirror.qml:10-13`; nunca tocar materiales compartidos por identidad).

Recomendación: B1 primero (correctitud), luego 3+2 (transformes compartidos + pose estática) y 4 (fade). La opción 1 queda como atajo configurable si el coste sigue alto con n grande.

## 7. Contratos que cualquier cambio debe respetar

- `scripts/check-schema.py` (518 líneas): espejo de enums `main.xml ↔ constants.js` (nombres, orden, índices 0..n-1, `:275-300`); entry↔widget `kcfg_*` 1:1 (`:302-308`); clase de widget por tipo (`:321-334`); combos en orden del esquema (`:337-357`); rangos widget==esquema (`:359-369`); `<connections>` a widgets existentes (`:372-381`); nombres únicos (`:384-386`); `versionLabel == "kube-effect " + KPlugin.Version` (`:389-399`); páginas del stack en orden y mencionando su choice (`:407-445`); defaults NO-enum contra `DEFAULT_*` (`:164-184`). Append-last: los índices guardados en kwinrc nunca se mueven (`main.xml:667`; `InteriorSource.Atlantis=4` es el último (`main.xml:620-629`, `constants.js:131-137`). Subir `AtlantisFishCount` a 24 exige cambiar EN LOCKSTEP: `main.xml:674` (max), `config.ui:846` (maximum del spin), `atlantisConstants.js:42` (clamp), `atlantisSwim.js:17` (MAX_FISH) y los tests.
- `scripts/verify.sh` (165 líneas, 9 checks): qmllint con ALLOWED=`unqualified import unused-imports id-shadows-member property-override unresolved-type` (`:15,24-52`; `missing-property`/`incompatible-type` NO admitidos → silenciar en el sitio, como hacen los ficheros Atlantis); qmlformat (`:54-73`); xmllint (`:76-77`); metadata JSON (`:80`); check-schema (`:83`); bash -n del arnés (`:86`); store-only (`:92-100`) + assets 7b (`:102-118`); tests qmltestrunner (`:120-127`); i18n 6 locales completos y `.mo` byte-idéntico (`:130-162`).
- Store-only: `package/` solo QML/JS/XML/UI/JSON + `locale/**/*.mo` + jpg/png en `backgrounds/` + glb/gltf/obj/bin/mtl/png en `examples/` (`verify.sh:92`). NADA de shaders nuevos (.vert/.frag/.qsb), C++ ni build. Assets nuevos del acuario: peces/corales `.glb` → `contents/examples/`; texturas jpg/png → `contents/backgrounds/` (patrón `sand-seabed.jpg`, `AtlantisSeabed.qml:58`). Hueco del gate 7b: solo verifica `EXAMPLE_PATHS` (`constants.js:206`); los peces de Atlantis (`Interior.qml:135`), la flora (`AtlantisFlora.qml:38`) y `sand-seabed.jpg` NO se verifican — conviene extender 7b (§9).
- i18n: fuente inglesa en `config.ui` + `i18nd`; dominio `kwin_effect_kube_effect`; 6 idiomas (es fr zh_CN ja de pt_BR), hoy 0 fuzzy y catálogos completos (po de 1106–1191 líneas). Cualquier string nuevo (hint del gate, knob de seed/vidrio) → `i18n.py extract` → msgmerge → build → verify. El helper puro y el gate runtime no añaden strings.
- Límites de tamaño: ficheros <1000 líneas. `constants.js` = 998 (¡2 líneas de holgura!: nada nuevo ahí; los resolvers Atlantis viven en `atlantisConstants.js`, 92 líneas, por diseño `:8-9`). Mayores actuales: `layerGeometry.js` 582, `InteriorModel.qml` 527, `Interior.qml` 494, `Cube.qml` 455, `ScreenView.qml` 417, `gltfAnimation.js` 386, `atlantisSwim.js` 230 (holgado para el clamp radial).
- Tests: 13 ficheros en `tests/` (AGENTS.md dice 10: desactualizado). Atlantis: `tst_atlantis_swim.qml` (119 líneas, 10 funciones; paredes en `:39,93`) y `tst_atlantis_resolvers.qml` (66 líneas, 7 funciones). Suite de lógica pura sin KWin/escena: todo helper nuevo (gate, clamp radial, volumen) se testea ahí offscreen.
- Runtime: gate XHR `QML_XHR_ALLOW_FILE_READ=1` (setup único del usuario, `InteriorModel.qml:239`); KWin cachea QML en memoria → reiniciar KWin o arnés anidado tras cambios (bug #514131); pruebas visuales SOLO el usuario (`scripts/kwin-nested-test.sh`); ProceduralMesh exige Qt 6.6+, Helpers/Torus 6.9+ (AGENTS pitfalls).
- Aislamiento de módulos (contrato documentado en `Interior.qml:19-22`): AssetUtils SOLO en `InteriorModel.qml` tras Loader; Helpers SOLO en `InteriorTorus.qml` tras Loader. HOY VIOLADO: `AtlantisWater.qml:16` y `AtlantisSeabed.qml:14` importan Helpers directamente y son hijos inline de `Interior` (`:453,462`) → sin el módulo, falla el componente `Interior` entero (y con él `Cube`, hijo inline `Cube.qml:230`), no solo el agua. `AtlantisWaterMesh.qml` (holder Item tras Loader, 49 líneas) existe pero está HUÉRFANO: nadie lo referencia. Deuda B8/B9 en §8.

## 8. Bugs y deuda detectados (consolidado)

| # | Hallazgo | Cita | Impacto |
|---|---|---|---|
| B1 | Nodos espejo de peces/flora/burbujas re-parentados al cubo real, fuera del flip | `FloorMirror.qml:244`, `Aquarium.qml:112`, `AtlantisFlora.qml:75`, `AtlantisBubbles.qml:66` | Cardumen duplicado dentro del cubo; sin reflejo de peces |
| B2 | `swimClip=1` pero Swim es índice 0 en los 3 .glb | `Aquarium.qml:62`; JSON medido: clownfish [Swim,Idle], reef-fish [Swim,Dart], seahorse [Swim] | Peces en clip Idle/Dart; seahorse estático |
| B3 | `solid.faceSides` no existe (es `geometryCount`) | `AtlantisWater.qml:40`, `AtlantisSeabed.qml:32` vs `Cube.qml:49`, `CapsPair.qml:96` | Agua/suelo no pintan en polígono (mesh vacío) |
| B4 | `Constants` sin importar en AtlantisSeabed | `AtlantisSeabed.qml:12-16,32` | ReferenceError en rama cilindro |
| B5 | Contención rectangular W/2 + banda Y ±80 px fija | `Aquarium.qml:93-94,165-166`, `atlantisSwim.js:110-126,217-219` | Peces fuera del sólido (N=3, tambor 3 slots, esquinas N=4 cilindro); nado sobre la superficie en cubos bajos |
| B6 | `AtlantisSeed` muerto: sin entry/widget/alias/forward | `Interior.qml:78,128`, `FloorMirror.qml:282`; ausencia en `main.xml`, `config.ui`, `Cube.qml:217-228`, `ScreenView.qml:302-312` | Semilla siempre 0; «recargo» inexistente |
| B7 | `AtlantisGlassOn` cableado sin consumidor | `main.xml:703`, `config.ui:878`, `Interior.qml:133` | Checkbox del KCM no hace nada |
| B8 | Helpers importado fuera de Loader en hijos inline de Interior | `AtlantisWater.qml:16`, `AtlantisSeabed.qml:14`, `Interior.qml:453,462` vs contrato `:19-22` | Sin módulo Helpers cae TODO el interior/cubo, no solo el agua |
| B9 | `AtlantisWaterMesh.qml` huérfano (49 líneas, nadie lo carga) | grep sin referencias | Fichero muerto en el artefacto de tienda |
| B10 | lettuce-coral sin clips → warn por holder/activación (×2) | `InteriorModel.qml:220-221`, `AtlantisFlora.qml:38` | Ruido en journal |
| B11 | `summary` no etiqueta Atlantis (cae en "preset:") | `Interior.qml:256-271` | DebugHud engañoso |
| B12 | `bubble-1.png` en examples sin uso en código | grep sin referencias | Asset muerto (o billboard futuro) |
| B13 | Placeholder muerto en initialPosition (`bottom`, count=1) | `atlantisSwim.js:67,82`; re-spawn real en `Aquarium.qml:132-137` | Código muerto; doble colocación inicial |
| B14 | atlantisTimer corre con fishOn=false y en pantallas ocultas | `Interior.qml:488`, `ScreenView.qml:98-99` | Ticks inútiles (coste menor, higiene) |

## 9. Mejoras priorizadas (con ficheros y riesgo)

P0 — correctitud antes que rendimiento:

1. Gate >3 (§4, requisito usuario). Ficheros: `atlantisConstants.js` (helper puro), `Interior.qml:119` (una expresión), `tests/tst_atlantis_resolvers.qml`. Riesgo: BAJO (aditivo, testeable offscreen, sin esquema). Verificación: tests + visual usuario con 1/2/3/4 escritorios en arnés anidado.
2. Fix parenting del espejo (B1). Ficheros: `Aquarium.qml:111-115`, `AtlantisFlora.qml:74-75`, `AtlantisBubbles.qml:65-66` (parent al nodo propio del bloque, no al solid), `Interior.qml` (para Atlantis, placement identidad o compensación documentada). Riesgo: MEDIO (cambia el frame de los nodos; requiere prueba visual). Alternativa mínima: input `sceneRoot` que FloorMirror fija al nodo espejo.
3. Fix mallas agua/suelo (B3+B4). Ficheros: `AtlantisWater.qml:40`, `AtlantisSeabed.qml:32` (`faceSides` → `geometryCount`, patrón `CapsPair.qml:96`) + import `constants.js` en Seabed. Riesgo: BAJO. Efecto: el agua y el suelo marino por fin pintan en polígono.
4. Fix clip Swim (B2). Ficheros: `Aquarium.qml:62` (swimClip 0) o mejor resolución por nombre con `Gltf.clipNames` (`gltfAnimation.js:152`) expuesta por `InteriorModel`. Riesgo: BAJO. Efecto: los 3 peces nadan de verdad.
5. Contención N-gono/cilindro + banda Y (§3). Ficheros: `atlantisSwim.js` (wallAvoidance + clamp), `Aquarium.qml` (walls con apotema/sides/radio/cylinderActive), `tests/tst_atlantis_swim.qml`. Riesgo: MEDIO (cambia comportamiento; mantener fallback defensivo para degenerados).

P1 — coste dentro de la pecera:

6. Espejo barato: transformes compartidos + pose estática (§6 opciones 2+3) y fade (§6 opción 4). Ficheros: `InteriorModel.qml` (input animate/sceneRoot), `Aquarium.qml` (modo espejo), `Interior.qml` (exponer aquarium/fishState), `FloorMirror.qml` (forward de referencia viva), `AtlantisWater/Seabed/Bubbles/Flora` (mirrorStrength). Riesgo: MEDIO. Ahorro: ~50% del coste del acuario con fase exacta.
7. Higiene de timers (B14): `atlantisTimer.running` &= fishOn && pantalla visible (forward `drawOnThisScreen` `ScreenView.qml:98` → Cube → Interior); valorar un único reloj compartido o dt real en vez de 16 ms fijos (`InteriorModel.qml:486`). Riesgo: BAJO.
8. Aislar Helpers (B8+B9): agua/suelo tras Loader source URL (patrón `InteriorTorus`), reutilizar o eliminar `AtlantisWaterMesh.qml`. Riesgo: MEDIO (degradación sin módulo debe limitarse al agua).
9. Burbujas con pool y spawn periódico en esquinas del polígono: pool fijo (p.ej. 16) creado una vez, re-target de animaciones en vez de destroy/create, UN material compartido, spawn en los azimuts de esquina α = step·(k+0.5) con radio ~0.9·rho de la silueta de tapa (`capGeometry.js:94-99`), periodo escalonado por semilla. Ficheros: `AtlantisBubbles.qml:50-105`. Riesgo: BAJO-MEDIO (visual).

P2 — features y deuda:

10. Variabilidad de peces por escala no uniforme: jitter por pez (0.8–1.2) en el nodo escena (scale xyz distinto), presupuesto contain-fit por pez y `body` del Boids coherente (`Aquarium.qml:125-127,179`, `interiorGeometry.js:26-44` es uniforme: la variación va en el nodo, no en el fit). Riesgo: MEDIO (interacción con contención y bounds).
11. Hasta 20–24 peces: lockstep esquema/widget/clamp/MAX_FISH (§7) + vecindad acotada (top-k vecinos o rejilla espacial) si n>12; REQUIERE el espejo barato (P1-6) antes: sin él, 54 holders y ~15 MiB por activación (§2). Riesgo: ALTO sin P1; el O(n²) puro (552 pares/tick) es asumible en JS.
12. Seed (B6): entry `AtlantisSeed` append-last + widget + alias Cube + forward ScreenView, o eliminar resolver/forward muerto. Riesgo: BAJO; ciclo i18n si hay label nuevo.
13. Vidrio (B7): decidir con el usuario implementar (malla lateral Blend sobre la silueta, store-only safe, sin shaders) o retirar entry+widget. Riesgo: MEDIO (esquema/publicación).
14. Extender verify 7b a los assets Atlantis (fishPaths, floraFiles, sand-seabed.jpg) como hace con EXAMPLE_PATHS (`verify.sh:102-118`). Riesgo: BAJO (script fuera de package/).
15. Limpieza menor: B10 (warn lettuce: clip opcional para flora estática), B11 (summary atlantis), B12 (bubble-1.png), B13 (placeholder). Riesgo: BAJO.

Regla de oro para todas: un cambio por vez, `scripts/verify.sh` en verde + gate Sonar, prueba visual del usuario en el arnés anidado antes del siguiente (AGENTS.md). Ninguna mejora toca LOD de capas, geometría del sólido ni capturas (§5).

## 10. Investigación pendiente y validación

- context7 `/qt/qtquick3d` devolvió CMake de tests/ejemplos, no semántica de RuntimeLoader (caché por instancia vs compartida). La afirmación «materiales por instancia» se apoya en el comentario del propio repo (`InteriorModel.qml:402-405`). Si se quiere confirmar la política de caché de RuntimeLoader/AssetUtils en Qt 6.x (posible ahorro de parseo entre holders del mismo .glb), pedir investigación profunda al coordinador → `@web-researcher`.
- Recomendado: validación con `@second-opinion` (la pide el coordinador/plan), en particular sobre B1 (parenting del espejo) y el diseño del gate >3 antes de implementar.
- Los contadores de canales/mallas/materiales de §2 están MEDIDOS del chunk JSON de los .glb incluidos; las cifras de escrituras/s y draw calls son derivaciones aritméticas de esos contadores (62,5 Hz por Timer de 16 ms), no perfiles de runtime. Perfil real (frame time con n=6/24, Floor on/off) queda para la prueba visual del usuario en el arnés anidado.

---

## Nota (post-upgrade)

Este informe es un análisis READ-ONLY del estado PREVIO al upgrade del
acuario. Tras la implementación el estado evolucionó: gate de volumen >=3
inclusivo (`atlantisVolumeOk`, el triángulo de 3 escritorios SÍ pinta; el
§4 original proponía >3 y queda como histórico por requisito posterior del
usuario), clip de nado por nombre `"Swim"`, mesh de agua/suelo tras Loader
con `geometryCount`, espejo que comparte los transforms del líder (sin
segundo Boids), `AtlantisSeed` vivo, `AtlantisFishCount` máx 24,
`InteriorObject` reindexado Off=0/Torus=1 y check 7c de assets en
`verify.sh`. La fuente vigente es `AGENTS.md` (raíz); este documento no se
reescribió.