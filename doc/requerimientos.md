# Requerimientos — Kube Effect

Qué debe hacer el efecto y cómo se configura. Empieza por el vocabulario exacto;
luego cada requerimiento con su clave de configuración, tipo y rango. **No se
limita a un mínimo**: se define el alcance completo (la implementación puede ir
por fases, pero el spec es entero).

## 0. Vocabulario (definiciones exactas)

- **Escritorio virtual**: uno de los N espacios de trabajo de KDE. El sólido
  coloca uno por **cara**.
- **Cara (face)**: un lado del sólido; muestra UN escritorio: su **fondo de cara**
  - sus ventanas.
- **Sólido / forma**: el cuerpo que sostiene las caras. Dos formas:
  **polígono** (N caras planas en un N-gono) y **cilindro** (las mismas caras
  curvadas sobre un cilindro). Sin una tercera forma.
- **Fondo de cara**: el wallpaper REAL del escritorio de esa cara (el mismo que
  el usuario tiene puesto),**sin shaders**. Va detrás de las
  ventanas de la cara.
- **Superficie / piel**: NO existe. El sólido es solo caras; entre ellas se ve el
  casco. No hay paredes que "cierren" la forma. en el futuro las paredes tendran colisiones para poder poner efectos dentro pero por lo mientras esto estara asi
- **Tapa (cap)**: superficie de cierre **superior o inferior** del sólido — un
  plano (polígono o disco) que tapa un extremo del eje Y, una arriba y otra
  abajo, habilitables por separado. **Sí** es superficie de cierre (matiza
  ADR-003: la tapa cierra, la «piel» lateral sigue sin existir); es una pared
  transversal del sólido, no una cara lateral.
- **Casco**: el **espacio que rodea al sólido** cuando está activo (fondo /
  entorno). Se ve alrededor y a través de los huecos entre caras. Es configurable
  (color, degradado, vídeo, imagen…). NO es la superficie del sólido.
- **SkyBox**: una **forma concreta** de casco: una imagen **360 equirectangular
  (2:1)** que envuelve la escena y gira con el centro. Es un caso de "casco =
  imagen 360", **no un sinónimo** de casco. Un vídeo 360 es su equivalente en
  vídeo (skydome animado).
- **Interior**: el volumen dentro del sólido, donde viven los objetos decorativos.
- **Objeto interior**: elemento animado o estático dentro del sólido (3D, 2D,
  vídeo). El "centerpiece".
- **Opacidad** aquí se refiere al fondo de cara y a las ventanas; el casco es
  espacio (no se "opaca", se ve detrás del sólido).

## 1. Formas y reglas por número de escritorios

| Escritorios | Forma                                                                                                                                                                                                                                                                                                                                                                  | Interior                                              |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| 1           | Con `Polygon` (default): **hoja simple**, un solo quad; giro limitado a ±80° (el dorso se vería espejado, no debe verse). Con `Cylinder`: **tambor de 3 slots con 2 vacíos** — un arco de W en el slot 0 (azimut 0), los slots 1/2 sin cara: por ahí se ve el casco; giro **libre**, sin topes (§1.2)                                                                  | **No permitido** (no hay volumen)                     |
| 2           | Con `Polygon`: **hoja 2D doble cara**, un quad por escritorio, separación proporcional en z (`sheetGap`, ≥2 unidades); giro completo (cada lado es un escritorio real). Con `Cylinder`: **tambor de 3 slots con 1 vacío** — arcos en los slots 0 y 1 (azimuts 0° y 120°), el slot 2 sin cara (se ve el casco), giro **libre** sin topes, tick de selección 120° (§1.2) | **No permitido** (no hay volumen donde poner objetos) |
| 3+          | **Polígono** (default) o **Cilindro** — tambor cerrado de N arcos (elegible)                                                                                                                                                                                                                                                                                           | Sí                                                    |

**Regla permanente** (re-rectificada, ADR-026): con `Polygon` y 1-2
escritorios la forma es la hoja plana de siempre (ADR-024 intacto; allí
`CubeFaceDisplacement` solo fija el `sheetGap` proporcional). Con
`Cylinder` y 1-2 escritorios la forma curva **sí existe**: tambor de TRES
slots con las caras vacías enseñando el casco — R = 3(W+g)/2π con el hueco
g del usuario, giro libre sin topes (la banda [-60,60]/[-60,180] que se
probó primero hizo saltos y se retiró, ADR-025 pt.11). El polígono plano
empieza en 3. No hay placeholder: KWin siempre tiene al menos 1 escritorio
y la hoja simple ya es útil (ADR-024).

### 1.1 Polígono (default)

- N caras planas (una por escritorio) en el perímetro de un N-gono regular.
- No deforma nada: las caras son planas; se ven las aristas entre caras.
- N = número de escritorios (3 = triángulo, 4 = cubo, 5 = pentágono…).

### 1.2 Cilindro (implementado, ADR-025)

- Las MISMAS caras, pero curvadas sobre un cilindro. Mapeo **isométrico**: el
  cilindro es una superficie **desarrollable** (curvatura gaussiana K=0), así que
  un plano se envuelve sobre él **sin distorsión** (una recta se vuelve arco de
  igual longitud; el contenido no se estira).
- Con 3+ es el tambor cerrado de N arcos. Con 1-2 y esta opción el sólido es
  un **tambor de tres slots** (abajo), no la hoja; con `Shape = Polygon`
  1-2 es la hoja plana (ADR-024 intacto).
- Fórmulas reales (todas en `constants.js`, con `W` = ancho de cara, `H` = alto,
  `N` = nº de escritorios):
  - `g = max(0, CubeFaceDisplacement)` — en cilindro la separación es **hueco
    lineal entre arcos** y los valores negativos se tratan como 0 (la isometría
    no permite solapar: el arco tiene que medir W).
  - `R = N·(W + g) / (2π)` (`cylinderRadius()`) — el radio crece con el hueco.
  - `θ = W / R` por cara (`cylinderArcAngle()`); el arco mide `R·θ = W`
    **siempre** (isometría: la textura ni se estira ni se comprime). El hueco
    angular entre arcos es `2π/N − θ`, que sobre la superficie mide exactamente
    `g` px.
  - Malla del arco (ADR-026): `P(s,t) = (R·sin φ, t − H/2, R·cos φ − R)` con
    `φ = (s − W/2)/R`, `s ∈ [0,W]`, `t ∈ [0,H]` — generada **alrededor del
    nodo** (punto medio en el origen del Model, eje local en (0,0,−R)); la
    colocación por cara es la regla del polígono exacta:
    `position = rotar(azimut)·(0,0,R)` + `eulerRotation.y = azimut`, así cada
    cara lleva su centroide de sort a distancia R (la clave con la que
    QtQuick3D ordena la pasada transparente; antes el radio vivía en los
    vértices y todos los nodos compartían (0,0,0) → empates → el overlap que
    reportó el usuario). Los azimuts y `desktopAt()` no cambian de forma en
    ningún count (slot i en `120·i` por la grid `angleTick·index`).
  - UVs: `u = s/W`, `v = t/H` (convención medida del `#Rectangle` nativo: la
    base de la cara lleva `v = 0`), con lo que el compuesto de la cara se ve
    igual de derecho que en el polígono.
  - `ProceduralMesh` (`QtQuick3D.Helpers`) con **64 segmentos fijos**, una sola
    malla compartida por las N caras, reconstruida SOLO al cambiar (W, H, R).
    **Sin vertex shader.**
- Con `g = 0` los arcos se tocan: cilindro cerrado pero **sin piel** (ADR-003:
  la superficie entre caras no existe). Con `g > 0` entre arcos se ve el casco,
  igual que por los huecos del polígono. Nota: el texto anterior de esta
  sección usaba la notación `arco = R·θ`; se conserva la relación, pero `θ`
  ahora es consecuencia de R (arriba), no un ajuste libre.
- Cámara: `R` sustituye al apotema del polígono — `faceDistance = viewRadius =
R`, y close/distant/límites de zoom usan la infraestructura existente
  (ADR-022/024) sin fórmulas nuevas.
- **Tambor de tres slots (1-2 escritorios, ADR-025 pt.11 re-rectificado por
  el usuario, ADR-026)**: la banda con topes (primero ±80/±120, después
  [-60,60]/[-60,180]) se probó en el anidado y **se retiró**: los clamps
  "hacían saltos raros y se sentían poco fluidos". Con `Shape = Cylinder` y
  1-2 escritorios el sólido es el propio tambor corriendo con **N = 3**:
  - Geometría fija de 3 slots: `R = 3·(W + g) / (2π)` — `cylinderRadius(3, W,
g)`, **el hueco lineal g del usuario aplica** (antes, con el segmento,
    R era el fijo 3W/2π y g no pintaba). Con g = 0 el arco del slot mide
    exactamente un tercio de círculo (θ = 120°).
  - Las caras ocupan los slots 0..count-1 (azimuts 0° y 120° por la grid
    `angleTick·index`, `angleTick = 360/max(3, count)`); los slots sin
    escritorio **no se crean**: no hay panel, por ahí se ve el casco — se
    ve "como si hubiera 3 escritorios" con huecos, la petición literal del
    usuario.
  - Giro **sin topes** (rango abierto igual que el tambor,
    `azimuthRangeFor` → `[null, null]`): rotación completa, sin clamps ni
    wraps asimétricos; el dorso espejado de los arcos lejanos se tolera por
    los huecos y cantos igual que en el tambor de 3+ (ADR-023). Estados:
    la aritmética estándar verbatim (con 1 cara en reposo el target es
    azimut 0 → **la cara queda siempre de frente al activar**). **Las
    flechas solo visitan caras reales** (ADR-026b): si la grid tiene huecos
    (el tambor de 1-2: slot 2 vacío), cada flecha avanza a la siguiente
    CARA real en la dirección pedida con wrap completo — con 2 escritorios
    0↔120 por ambos lados y **nunca 240**; con 1 no-op; con la grid llena
    (tambor 3+, polígono, hoja doble) la cuenta ±tick verbatim de siempre
    (paridad ADR-022/024). El drag sí puede dejar la cámara frente a un
    slot vacío (el casco es vista válida); desde ahí las flechas salen al
    parar en la cara real más cercana en la dirección pedida.
  - Selección: `desktopAt` estándar sobre la grid — slot vacío → delegate
    ausente → `null` → Enter/click no-op (guardas ya existentes, sin helper
    dedicado; `cylinderSegmentDesktopAt`, `cylinderSegmentAzimuth`,
    `cylinderArcRadius` y `cylinderAzimuthRange` murieron con la banda).
  - Cámara: `faceDistance = viewRadius = R` (la del tambor con N = 3) para
    **cualquier** count — 3, 2 o 1 — **con la malla activa
    (`QtQuick3D.Helpers`)**; en el fallback sin módulo — igual que en el
    transitorio de mount — la rama hoja/poligonal es la representación
    legítima y close/distant miden contra ella (ADR-026b: con 1-2 y
    tambor en efecto el `viewRadius` no puede tomar la rama de la hoja;
    **close/distant nunca quedan dentro del
    tambor** y los topes de rueda valen `[0.6·R, 8·R]`, con R≈776 nada de
    radios 32/28 dentro del sólido). Honestidad del close: llena la pantalla
    en **vertical** (la generatriz no se deforma); en horizontal la cuerda
    del arco ≈ 0.826·W con g = 0 → close deja ~8-9 % de casco a cada lado
    (bordes curvos proyectados, no un bug).
- **Culling: NoCulling siempre, también en cilindro** (rectificación del
  usuario sobre ADR-025 pt.12): la pared interior espejada de las caras
  traseras **debe verse** por los huecos y cantos — paridad con el polígono
  (ADR-023); lo que no debe es pintarse ENCIMA de las frontales (overlap,
  sobre todo al girar). Un `BackFaceCulling` dinámico (fuera de 1.05·R) se
  probó y **se retiró del runtime**: suprimía las dos cosas. El helper puro
  `cylinderCullMode(cam, r)` (tokens 1/0) queda en `constants.js` testeado
  como semilla documentada del fix real, que es de orden de pintado: el
  overlay imprime `blend=0|1` (`1` = las caras están en la pasada
  transparente por `FaceOpacity/FaceRotationOpacity < 0.99`) para que la
  captura del momento «encima» distinga el orden por centroide (blend=1) de
  un bug de profundidad (blend=0).
  **Resuelto (ADR-026)**: el interior se ve por huecos y canto correcto — la
  pared lejana **nunca** se pinta encima de una frontal; cada cara lleva su
  centroide de sort a distancia R (colocación como el polígono) y el material
  elige la pasada por umbral (`Mask` en reposo escribe profundidad, `Blend`
  al girar ordena de atrás adelante), con los huecos de la textura siguiendo
  translúcidos.
- Con `Shape = Polygon` los casos 1-2 siguen siendo la hoja plana exacta de
  §1.3 (ADR-024 intacto).

### 1.3 Hoja 2D plana (1-2 escritorios, Shape = Polygon)

La hoja vive dentro de `Cube` (ADR-024): con menos de 3 escritorios el sólido no
es un polígono, son quads pegados en el centro. `ScreenView`, el casco, las
capturas, la dim, el debug y la cámara son los mismos que con cubo. Con
`Shape = Cylinder` estos dos casos son un **tambor de tres slots** (§1.2,
ADR-025 pt.11 re-rectificado + ADR-026), no la hoja; lo de abajo es la
representación plana, default e intacta — y el destino del fallback
`Cylinder` sin `QtQuick3D.Helpers`.

**2 escritorios — hoja doble cara:**

- Un quad por escritorio, ambos en el centro del espacio, girados 0° y 180°
  (cada uno mira a un lado). **Separación proporcional (≥2 unidades)**
  (`sheetGap` = 0.5 % del `viewRadius`, suelo 1, las dos caras quedan a ±gap):
  un hueco fijo de 1 px se come con la cuantización del depth buffer (24-bit,
  `clipNear` 10) y puede Z-fightear en 4K lejos; proporcional, no.
- `Material.NoCulling` (como las caras del cubo): cada lado se ve desde fuera.
- Giro **completo**: cualquier azimut muestra un escritorio real; al pasar de
  ±90° se ve el otro. El tick es de 180° (las flechas saltan de cara a cara).

**1 escritorio — hoja simple:**

- Un solo quad (frente, z = +`sheetGap`, el lado que mira la cámara en reposo;
  ver ADR-024).
- Con `NoCulling` el dorso muestra el contenido **espejado**, así que el giro se
  **limita a ±80° de azimut** (160° de recorrido): el revés nunca queda frente a
  la cámara. El límite es fijo en `constants.js` (`SHEET_AZIMUTH_LIMIT_DEG`);
  no hay clave de configuración (futuro si el usuario la pide).
- Las flechas eligen la siguiente **cara real** (una sola cara →
  la misma: delta 0, sin salto; helper puro `arrowAzimuth` con el rango
  `flatAzimuthRange(1)` = [-80, 80]); la activación y los estados siguen a
  `desktopAzimuth` (la cara del escritorio actual, no tick crudo).
- El arrastre que cruza ±180 **no teletransporta**: el drag clampa la suma
  directa (sin `%360` ni normalizar); solo las flechas y los estados
  normalizan (`arrowAzimuth` / `clampAzimuthRange`).

Común:

- Sin interior (no hay volumen). El casco se sigue viendo alrededor.
- Esta sección es la representación con `Shape = Polygon`; con `Cylinder`
  1-2 escritorios el sólido es el tambor de tres slots (§1.2) — geometría
  fija N = 3, slot 0 en 0°, giro **libre** sin topes y tick 120°.
- **`CubeFaceDisplacement`**: en la hoja su `faceDistance` es el
  `sheetGap` de las caras, no el radio de un polígono — el hueco g del KCM
  no se lee aquí (la hoja vive del §1.3). En el cilindro, en cambio, g
  **sí aplica a todos los counts** (tambor 3+ y tambor de tres slots 1-2:
  R = 3(W+g)/2π; ADR-026), con los negativos clampeados a 0 (ver §4).
- Cambiar el nº de escritorios **con el efecto abierto** re-sincroniza la
  cámara (`Connections` sobre `cube.faceCount`, y también sobre
  `cylinderActive` cuando cambia la forma sin cambiar el
  número): re-clampa el azimut al límite de la forma nueva, re-alinea al
  escritorio actual y recalcula el `radius` con el `viewRadius` nuevo (los
  `PropertyChanges` de los estados mueren al primer arrastre/flecha/rueda;
  el handler reescribe rotation/radius explícitamente).

## 2. Sólido: caras

- Cada cara = captura del **wallpaper real** de su escritorio (QML, sin shader)
  - las ventanas de ese escritorio.
- Sin piel/superficie entre caras.
- Sin espejo ni reflexión de contenido (exigirían shader; fuera).

## 2.0 Transparencia de caras (opacidad al girar)

Las caras pueden ser semitransparentes mientras el cubo gira, para ver el casco
y las caras de detrás a través del sólido (como la transparencia de Compiz). En
reposo vuelven a ser opacas por defecto. Es modificable y aplica a **las dos
formas**: la opacidad se aplica al material de cada cara, no a su geometría,
así que la malla curva del cilindro (ADR-025) la hereda sin cambios.

| Clave                 | Tipo   | Rango  | Default | Requerimiento                                                     |
| --------------------- | ------ | ------ | ------- | ----------------------------------------------------------------- |
| `FaceOpacity`         | Double | 0.1–1  | 1       | Opacidad de las caras en reposo (1 = opacas, como el cubo virgen) |
| `FaceRotationOpacity` | Double | 0.1–1  | 0.7     | Opacidad de las caras SOLO mientras gira (semitransparente)       |
| `FaceFadeMs`          | Int    | 0–1000 | 120     | Fundido entre opacidad de reposo y de giro (0 = corte seco)       |

Reglas:

- «Gira» es la misma señal que la atenuación del casco: arrastre con el puntero
  (`CubeCameraController.busy`) **o** la animación de rotación (flechas,
  activación, cambio de escritorio). El zoom con rueda NO cuenta.
- Mínimo 0.1 (no 0): una cara invisible no se puede elegir ni clicar; el rango
  evita el sólido fantasma.
- La opacidad multiplica el alfa del material de la cara (ADR-026: `PrincipledMaterial.opacity`
  con `alphaMode` por umbral — `Mask` en reposo **solo en las caras
  cilíndricas** (`alphaCutoff` explícito 0.5), `Blend` al girar; el polígono y
  la hoja conservan `Blend` en reposo, paridad con el look virgen de ADR-023);
  el casco NO se atenúa por esto (eso es `DimWhileRotating`, §5.1, y sigue siendo
  independiente).
- **Todas las caras se pintan siempre** (ADR-023, sustituye el LOD de
  ADR-022 punto 3): no hay ocultado por orientación. Con `CubeFaceDisplacement
  > 0` los interiores de las caras traseras se ven a través de los huecos
  > entre caras (el cubo usa materiales sin culling); es **intencionado** — es
  > el look del cubo virgen de KDE, y ocultar esas caras abría agujeros por los
  > que asomaba el casco en reposo (medido en el anidado 2026-11-25). El coste
  > de capturas se atacará con LOD real por distancia cuando llegue
  > WindowLayering (§2.1), no por orientación. Con alfa < 1 el material entra en
  > el pase transparente de QtQuick3D, que ya ordena de atrás hacia delante; no
  > se reordena el modelo a mano.

## 2.1 Capas de ventana (z-index / separación de ventanas)

Con `WindowLayering` activo, cada ventana de una cara es su propio quad 3D,
empujado hacia **FUERA** del sólido (+z, la normal de la cara) según su orden de
apilado real (z-index del escritorio) — **enmienda medida 2026-11-27**: hacia
dentro los huecos dejaban ver el interior del cubo (cuña blanca de quads/caras
lejanas, «ABA» espejado) y las ventanas se leían hundidas, y el quad casi
coplanar con su cara parpadeaba al girar (sort de centroides inestable). La cara
NO se mueve: sigue siendo la superficie del shell, pero su grab pone `wId = ""`
en cada ventana que gana capa — el compuesto queda con un **hueco transparente**
exacto donde estaba la ventana (el hueco se queda: sin él, la ventana plana y su
quad se dibujarían doble) y el quad flota **delante de su propio hueco**, siendo
la ventana de mayor z-index la **más cercana al observador**. El **plate vela los
huecos** (z = −2, justo detrás del plano de la cara) para que no asome el
interior. Las ventanas solapadas se separan en profundidad y la de atrás
se ve por los bordes del hueco (parallax). Con el flag apagado (default) una cara
= un compuesto plano, píxel a píxel como hoy (ADR-028).

| Clave                     | Tipo   | Rango    | Default   | Requerimiento                                                                                     |
| ------------------------- | ------ | -------- | --------- | ------------------------------------------------------------------------------------------------- |
| `WindowLayering`          | Bool   | —        | **false** | Cada ventana como capa 3D (si false, una cara = un compuesto plano; paridad píxel con el virgen)   |
| `WindowLayerGap`          | Int    | 0–600 px | **30**   | Paso de profundidad entre capas (hacia fuera, +z); 0 = todas a +ε, paridad con el plano                 |
| `WindowLayerLodFaces`     | Int    | 0–8      | 1         | Caras alrededor del escritorio actual con capas (distancia por índice; 0 = todas)                  |
| `WindowLayerPlateOpacity` | Double | 0–1      | **0**       | Velo oscuro justo detrás del plano de la cara (z = −2): vela los huecos para que no asome el interior del sólido. Default 0 = sin velo (opt-in: con la losa al rect calculado el residual es pequeño; el interior solo asoma en oblicuo marcado y el usuario lo sube si le molesta)      |
| `WindowLayerRotationOpacity` | Double | 0–1   | 0.7       | Opacidad ABSOLUTA de las capas al girar (en reposo valen SIEMPRE 1); 1.0 = ventanas sólidas también al girar, ordenadas por profundidad; default = paridad con el fundido de la cara |
| `WindowLayerThickness`       | Int    | 0–300 px | **0**    | Grosor de la losa (request; efectivo = min(pedido, fittedGap/2)); 0 = plano exacto (paridad píxel) (ADR-028 enmienda 2026-11-28) |
| `WindowLayerEdgeColor`       | Color  | —      | #141719   | Tono del canto de la losa (se ilumina con el headlight anclado a la cámara; solo con capas activas) |
| `WindowLayerShadow`          | Int    | 0–120 px | 0       | (medido en campo con la X: ≈32 px por lado en Breeze; la asimetría aparente derecha/abajo es perspectiva, no margen distinto). **No se aplica a ventanas maximizadas / pantalla completa / sin borde** (`maximizeMode`/`fullScreen`/`noBorder`): esas no llevan sombra y recortarlas cortaría contenido real. Margen (px) que la captura trae **dentro** del item alrededor del cuerpo visible (la sombra de la decoración). Recorta la textura Y encoge la caja ese margen por cada lado, de modo que el canto abraza el borde real de la ventana. 0 = no recorta nada (comportamiento anterior, paridad píxel). Medido en campo 2026-11-28 con la X de diagnóstico: la X y el canto coincidían entre sí y ambos quedaban FUERA de la ventana por los cuatro ejes |
| `WindowLayerRimMode`         | Enum   | Pixels 0 / Percent 1 | **Pixels** | Selector del recorte del canto: **Pixels** usa `WindowLayerShadow` (N px por lado); **Percent** escala el rect respecto a su centro con `WindowLayerRimPercent`. Recorte y caja se encogen siempre juntos; la X sigue marcando el rect completo |
| `WindowLayerRimPercent`      | Double | 0–100 % | 100       | Tamaño del rect del canto como % del rect de la fila desde el centro hacia las esquinas: 100 = rect completo, 90 = un 10 % menos por lado, 50 = esquinas del canto a mitad de camino centro→esquina, 0 = rect completo (guardia: un rect de tamaño cero dejaría la capa invisible) |
| `WindowLayerMarker`          | Bool   | —      | **false** | **Diagnóstico, no efecto** (pestaña Advanced): punto rojo de 24 px en el centro geométrico de cada capa (la MISMA fórmula que usa el slab, `rowCenterX/Y`) y líneas punteadas amarillas de ese centro a las CUATRO ESQUINAS del rect de la fila (malla `Lines` sobre el mismo cuadrado unitario que la caja), delante del frente. Mide a ojo, con la rejilla de 100 px del wallpaper: si la X no acaba donde acaba el canto ⇒ el canto está en otro rect (la captura trae la sombra dentro del item); si la X coincide con el cuerpo visible pero el canto parece separado ⇒ lo separa la perspectiva del apilado hacia fuera. Default **false** desde 2026-11-29 (decisión del usuario): se enciende solo al medir; sin `WindowLayering` no pinta nada (paridad píxel intacta) |

Reglas de grosor (slab, reconstruido desde cero 2026-11-28; forma FINAL
tras el test de campo del mismo día — aceptaciones A1–A6):

- **El ORDEN nunca depende de la calibración** (regla dura, lección de campo
  2026-11-28: acoplar el ladder al canto mató la feature en runtime — las
  capas pending caían a un plano sin separación ni parallax): el ladder
  (z = layerDepthOut por rank, monotonía estricta, fittedGap, cap) se aplica
  SIEMPRE que la capa exista, en TODOS los estados (off/pending/measured/
  full/failed). Lo único que depende del estado es la FORMA: caja con canto
  frente a quad plano, y el crop.
- **A1 paridad del frente**: el contenido del frente de la losa se ve al
  MISMO tamaño y posición que el gemelo plano (flag off), tolerancia ±2 px
  (medido en el probe: 0 px). El runtime NO mide nada: el rect visible se
  CALCULA con la fórmula derivada de la fuente real de la clase (KDE/kwin
  v6.8.3 src/scripting/windowthumbnailitem.cpp: la captura es el
  visibleGeometry completo —líneas 119-121—, se pinta en paintedRect —344,
  407-428—, tamaño implícito el frame —399-405). El término de centrado del
  item cancela el split L/R de la sombra: el cuerpo pintado cae CENTRADO en
  el item, inseto (row − frame)/2 por lado — dos números QML-visibles (row =
  x/y/width/height, frame = frameGeometry, window.h:612). crop = ese
  sub-rect normalizado; caja = ese rect; el gemelo plano (grab de la cara)
  no se toca.
- **A2 canto al borde visible (por fórmula)**: la caja encaja el cuerpo
  CALCULADO por los 4 lados. Límite conocido y documentado: si la sombra real
  no es simétrica (Breeze), el centro calculado se desvía como mucho
  (asimetría/2) ≈ 10 px respecto al frame global — una propiedad del pintado
  de la propia clase, medible con la rejilla del wallpaper. Estados de
  forma: runtime (bb=off) → caja desde el primer frame; escenario pending →
  quad plano CON ladder (nunca canto despegado); full (frameless/maximizada,
  row == frame) → crop identidad + caja == item (A6); failed → plano con
  ladder y flag visible. En runtime NO hay grab: grabToImage sobre un
  Texture.sourceItem no completa y perturba la textura compartida (campo
  2026-11-28); la medición por seam queda solo para el gate.
- **A2.b el canto de una cara girada se COLAPSA (campo 2026-11-28)**: el
  grosor efectivo se multiplica por el facing de la cara
  (`eff × facingFade(cos)`, cos entre la normal de la cara y el yaw vivo de
  la cámara) y el box se desplaza medio grosor para que el FRENTE siga
  clavado en el ladder. Una cara a ~90–120° queda con profundidad 0 (frente y
  dorso texturados, sin canto suelto); la cara que se mira conserva el grosor
  entero. Motivo medido: el box cerrado de una cara girada solo dejaba ver su
  lateral de 10 px — barras negras flotando sobre las caras vecinas. Gate:
  escenarios `camerayaw120`/`camerayaw60` y rechazos «sides left visible on a
  face facing away» / «depth collapse moved the front off the ladder».
- **A3 grosor**: default 0 px (sin canto por defecto, decisión 2026-11-29) (2 px no se leía, medido); efectivo =
  min(request, fittedGap/2) => dos losas nunca se atraviesan; el FRENTE pisa el
  ladder (centro = profundidad − eff/2); 0 = plano exacto (paridad píxel con
  el modelo sin grosor, Loader del SlabMesh inactivo).
- **A4 dorso de cristal**: detrás de la capa se ve la MISMA ventana espejada
  (subset posterior = mismo objeto de material que el frente: una captura,
  UVs estáticas + punto de vista dan el espejo), nunca losa negra
  (BackFaceCulling en los tres materiales: NoCulling dejaba ver la pared
  interior negra por los píxeles alfa del buffer, medido).
- **A5 volumen, no sombra**: el canto usa lighting Fragment + una luz
  direccional anclada a la cámara que SOLO existe con el flag
  (`WindowLayering`) encendido (Repeater3D model 1/0): flag off = cero nodos
  de luz y las caras intactas (paridad del cubo virgen). Frentes, caras,
  plate y tapas siguen NoLighting.
- **A6 maximizadas/frameless**: sin decoraciones ni sombra el cálculo da
  extra 0 (row == frame): crop identidad y caja == frame == grab == visible;
  en ambos casos la forma sale de la misma fórmula, sin recortes raros.

Reglas:

- Tope global del stack: **150 px**. Si no cabe, se **reparte** el paso sobre
  los `maxRank + 1` pasos que ocupa el stack (mismo paso menor para cada rango,
  orden preservado, sin aplanar dos capas en un plano) y la capa **más exterior**
  cae EXACTA en el tope (+`cap`, con el ε fuera).
- Presupuesto: **cap directo en TODAS las formas** (polígono, hoja y tambor). El
  presupuesto por representación `min(faceDistance · 0.5, cap)` quedó **sin
  efecto** con la enmienda: hacia fuera no hay paredes interiores que proteger
  (el `maxLayerDepth` por forma desapareció del código).
- Dirección: la ventana de **mayor z-index es la más cercana al observador** (la
  más exterior). **El stack flota entero** (medido 2026-11-27: con la de abajo
  en el +ε puro se leía «pegada al escritorio todo el tiempo»): la de abajo
  (rank 0) arranca a **+paso** (`fittedGap + ε`), cada rango sube un paso más y
  la de arriba cae en el tope (+`cap + ε` con overflow; una sola ventana con gap
  grande queda EXACTA en +cap). Excepción deliberada: **gap 0 = todas pegadas al
  plano (+ε, paridad con el cubo vírgen)**.
- **Orden en reposo (medido 2026-11-27)**: el centroide del quad no respeta el
  rank (lleva el offset lateral de su ventana), así que los quads usan el umbral
  Mask/Blend de ADR-026 sobre su opacidad efectiva: `≥ 0.99 → Mask` con
  `alphaCutoff 0.5` clavado (pase opaco, escribe profundidad — **en reposo gana
  el mayor z-index por geometría**, el interior lejano no gana píxeles),
  `< 0.99 → Blend` (al girar el orden vuelve a centroides: el intercambio
  residual solo existe **mientras gira**).
- **Opacidad de giro propia (`WindowLayerRotationOpacity`)**: en reposo las
  capas valen SIEMPRE 1; al girar toman el valor de la clave (absoluto; default
  0.7 =
  paridad con el fundido de la cara porque
  `Constants.faceOpacity(1, v, true) == v` y 0.7 es también el default de
  `FaceRotationOpacity`). Con 1.0 las ventanas quedan sólidas **y
  depth-ordered también al girar**; con valores bajos se vuelven velo. El plate
  funda con la pila (`plateOpacity × layerOpacity`). **Con capas apagadas las
  ventanas comparten la transparencia del escritorio (son píxeles del grab);
  esta clave solo actúa con las capas activas** (gate (g1): flag off + la clave
  a 0.2/0.7/1.0 → cero quads, grab íntegro, materiales de la cara siguen
  dependiendo solo de faceOpacity). Trade-off conocido: en reposo el borde
  AA/sombra de la ventana se corta duro en el cutoff (misma clase del hueco en
  cilindro).
- **Trade-off medido y aceptado**: al orbitar, los quads pueden asomar fuera de la
  silueta de su cara (ventanas flotando sobre el escritorio). Es el look pedido
  (metáfora del escritorio), no un defecto.
- Profundidad **fija** mientras gira (no se anima): el stack se lee como un sólido;
  animar el hueco produce un «pop» al parar.
- Solo cuentan las ventanas de esa cara/escritorio/pantalla. Descartes: las
  minimizadas no existen (igual que en el plano); **docks y ventana-wallpaper
  quedan planos en el grab, nunca se huecan** (un hueco sin su quad delante solo
  mostraría el velo: ventana fantasma). La capa de una ventana se libera con `wId = ""` (QUuid nulo,
  trucos-aprendidos §N), no con `visible: false`.
- **LOD = presupuesto de coste, no de orden**: el culling de `Model` no se propaga
  al `Texture.sourceItem`, así que una capa instanciada cuesta una captura por
  frame aunque no se vea; `WindowLayerLodFaces` limita cuántas caras instancian
  quads (distancia de índice al escritorio actual) y las demás mantienen el
  compuesto plano. El orden de pintado NO depende del LOD: lo dan los centroides de
  la pasada transparente (ADR-026) y el `Mask` con escritura de profundidad en
  reposo.
- Semántica ángulo/transparencia: en reposo (opacidad 1) cada cara es opaca, cada
  hueco lo cubre su propio quad flotando delante (y el velo a z = −2 detrás) — el
  escritorio se lee plano salvo por las capas; al girar
  (`FaceRotationOpacity`, ADR-021) las caras funden y se ven las pilas de las otras
  caras a través; en ángulo de dos caras simultáneas ambas pilas se ven y ordenan
  por centroide; en vistas muy picadas de arriba/abajo, con muchas ventanas, los
  stacks asoman por huecos y caras translúcidas. **La pila (quads + plate) funda
  con su propia opacidad de giro** (`WindowLayerRotationOpacity`, § arriba; el
  default 0.7 la hace fundar igual que la cara out-of-the-box): si solo fundiera
  la base, al girar quedarían ventanas duras sobre cara derretida.
- Picking: el quad es `pickable` y hace lo de su cara (clic → ese escritorio).
  No se activa la ventana clickeada: `Workspace::activateWindow` no está expuesto
  a QML en efectos (medido en `/usr/include/kwin`). Esta feature no toca C++ y
  debe seguir funcionando sin compilar.
- Orden determinista: mapa `internalId → stackingOrder` + contador `revision` que
  re-evalúa posiciones (no depende del orden de delegates); ventana cerrada sale del
  mapa (los `internalId` se reciclan y una entrada vieja daría rango equivocado a la
  siguiente ventana con ese id).
- Pasos dentro de la MISMA versión (0.0.0.6): primero polígono (sólido ≥3 y hoja
  1-2 — funciona desde 1 escritorio), después tambor (cilindro 1-2). Si en la
  verificación del anidado el tambor no cierra (coste o visual), las capas del
  tambor se apagan por código y esa fase se pospone sin cambiar de versión.
- Futuro con clave propia: curvar/deformar las capas con el cilindro (esta feature:
  quads **planos** sobre la normal de la cara) y colisiones con otros efectos.
- UI del KCM (reparto vigente, sustituye el de la enmienda 2026-11-27):
  la pestaña **Ventanas** contiene la feature entera — activador
  `WindowLayering`, paso `WindowLayerGap`, opacidad al girar
  `WindowLayerRotationOpacity`, coste `WindowLayerLodFaces`, velo
  `WindowLayerPlateOpacity`, grosor `WindowLayerThickness`, color del canto
  `WindowLayerEdgeColor` y recorte `WindowLayerRimMode` (+ su stack
  Shadow/RimPercent). Nada de la feature queda repartido entre pestañas.
  **Avanzado** conserva solo lo que no es aspecto de capas: atenuación al girar,
  pantalla del cursor, diagnóstico (`DebugOverlay`, `WindowLayerMarker`), la
  nota de QtMultimedia y el bloque Plus — patrón ADR-014. Las claves del esquema
  (main.xml) no se mueven: solo cambia dónde se pintan los controles.

## 2.2 Tapas (superior e inferior)

Dos superficies de cierre del sólido: la tapa de **arriba** y la de **abajo**, una
en cada extremo del eje Y (a `y = ± faceHeight/2`). Cada una se habilita por
separado y pinta un contenido propio (color, degradado o imagen) con su propia
transparencia. Cierran el volumen por los extremos, pero **no** son una «piel»
lateral: entre las caras sigue viéndose el casco (ADR-003 intacto en eso).

| Clave             | Tipo  | Rango                                            | Default   | Requerimiento                                                                                                      |
| ----------------- | ----- | ------------------------------------------------ | --------- | ------------------------------------------------------------------------------------------------------------------ |
| `CapTop`          | Bool  | —                                                | false     | Habilita la tapa superior                                                                                          |
| `CapBottom`       | Bool  | —                                                | false     | Habilita la tapa inferior                                                                                          |
| `CapContent`      | Enum  | Color 0 / Gradient 1 / Image 2 / Arrow 3         | **3**     | Qué pinta la tapa: color, degradado, imagen o marcador de orientación (flecha cian + cuadrante magenta; ver abajo) |
| `CapColor`        | Color | —                                                | `#1b3fd8` | Color sólido (y respaldo cuando la imagen falla)                                                                   |
| `CapColor2`       | Color | —                                                | `#0a1a5e` | Segundo color del degradado                                                                                        |
| `CapGradientType` | Enum  | LinearVertical 0 / LinearHorizontal 1 / Radial 2 | 0         | Tipo de degradado                                                                                                  |
| `CapGradientStop` | Int   | 0–100                                            | 50        | Proporción del degradado (posición del corte: 0 = todo `CapColor2` salvo borde, 100 = transición hasta el final)   |
| `CapImage`        | Url   | —                                                | vacío     | Imagen local de la tapa (solo `file:`/ruta local; nada remoto)                                                     |
| `CapImageFit`     | Enum  | Cover 0 / Contain 1 / Stretch 2                  | 0         | Ajuste de la imagen                                                                                                |
| `CapOpacity`      | Int   | 0–100                                            | 80        | Opacidad de la tapa (0 = transparente, 100 = opaca)                                                                |

Geometría por forma (una sola malla compartida, ver abajo):

- **Polígono** (3+ escritorios): la tapa se acota a las **esquinas de cara**,
  no a la intersección de los planos (ADR-027 enmendado). Con N =
  `geometryCount` (= max(3, nº escritorios)) y apotema = `faceDistance`
  (`W/2 / tan(π/N) + CubeFaceDisplacement`), la regla tiene **dos ramas
  continuas en d = 0** (`betaCara = atan((W/2)/apotema)`, `halfStep = π/N`):

  - `d ≤ 0` (`betaCara ≥ halfStep`, tolerancia 1e-9 rad): las caras se
    tocan o solapan y la tapa es el **N-gono inscrito de siempre** (N
    vértices a `apotema / cos(π/N)`, cada lado sobre el plano de una cara).
    Cero regresión del look virgen.
  - `d > 0` (`betaCara < halfStep`): las caras están separadas; 2N
    vértices en las **esquinas reales de cada cara** (`rho = hypot(apotema,
W/2)`, azimuts `step·k ± betaCara`). Cada cara queda cubierta de canto
    a canto (`|tangencial| = W/2` EXACTO) y el hueco entre caras se cierra
    con una **cuerda recta** entre la esquina derecha de una cara y la
    izquierda de la siguiente — cuerda que queda POR DENTRO de los planos
    (`apotema − d·sin²(π/N)`), así que el casco sigue viéndose a través del
    hueco: la tapa sella las caras, no los agujeros.

  Invariantes duras (medidas por `scripts/check-cap.py`, evaluadas **por
  cara en el marco local de esa cara**, nunca contra ejes del mundo): ningún
  vértice asoma por fuera del plano de ninguna cara (`dot(v, n_k) ≤
apotema`) y ninguno cruza la esquina de la cara sobre la que está
  (`|dot(v, t_k)| ≤ W/2`). La fórmula antigua (solo el N-gono
  `apotema/cos(π/N)` a cualquier d) sacaba puntas tangenciales de hasta
  +519.6 px (n=3, d=300, W=2560) — ver la enmienda en el ADR-027.

- **Cilindro** (tambor, a cualquier count incluido el tambor de 3 slots con
  1-2 escritorios): la tapa es un **disco** de radio `R = cylinderRadius`
  (la misma `R = N·(W+g)/2π` de ADR-025, con `g` del usuario), triangulado en
  **abanico** con `CYLINDER_SEGMENTS` (64) segmentos. Tapa también las cuñas
  vacías del tambor. Misma posición `y = ± faceHeight/2`.
- **Hoja 2D** (`Polygon` con 1-2 escritorios): no hay volumen, así que las
  tapas quedan **deshabilitadas por código** (no es una opción del usuario),
  igual que el Interior (§4): una hoja plana no encierra nada que tapar.
- **Malla compartida**: UNA sola `ProceduralMesh` por forma, reutilizada por las
  dos tapas (espejadas por rotación), igual que las caras comparten
  `CylinderArcMesh` (ADR-025). Sin shader: la tapa es un polígono plano (o
  disco) con la textura de contenido. **El eje del flip es Z, no X** (ADR-027
  enmienda 2, medido con píxeles por el gate retirado (doc/trucos-aprendidos.md sección P)): la tapa
  inferior es el mismo nodo con `eulerRotation.z: 180`, el único giro de 180°
  que vuelca la normal +Y → −Y **y** deja el anillo invariante (manda
  α → −α). Con `eulerRotation.x: 180` (α → 180°−α) el anillo quedaba girado
  medio tick: los vértices llegaban a 928 sobre la normal de cara (pared a
  472 → la tapa atravesaba las caras) y la frontera en el azimut del hueco
  caía a 472 (no cerraba la esquina) — el bug "180° volteado" reportado.
- **Culling / normales**: coherente con las caras → `Material.NoCulling`
  (ADR-025 punto 12 revertido): la tapa se ve igual desde arriba y desde abajo.
- **Orden de pintado**: las tapas aportan centroides de ordenación propios en
  Y (±H/2); la regla de ADR-026 (centroides + `alphaMode` explícito por
  umbral) se extiende a ellas (ADR-027 enmienda 2): **`Mask` con
  `alphaCutoff: 0.5` desde `CapOpacity` ≥ 99** (escribe profundidad: ningún
  empate de orden puede pintar una tapa lejana sobre una cara cercana) y
  **`Blend` por debajo** (transparencia translúcida real, ordenada por
  centroides). Nunca `Opaque`/`SetToOpaque`: pintaría de negro los agujeros
  de alfa (medido en ADR-026).
- **Marcador de orientación (Arrow, default nuevo)**: una tapa de color
  uniforme no permite leer rotación ni espejo — no se puede distinguir "la
  tapa está girada" de "la tapa se pinta encima" — así que `CapContent`
  cambia su default a **Arrow (3)** (añadido AL FINAL del enum: los enteros
  guardados no se mueven; los kwinrc existentes conservan su valor). El
  marcador (`CapArrow.qml`) dibuja sin assets: fondo `CapColor`, **flecha
  cian** apuntando al borde superior del ítem (que según el grab medido
  corresponde a `v → 1` = +z local, el azimut de la cara 0) y **cuadrante
  magenta** en la esquina superior-izquierda — la flecha sola no basta porque
  un espejo puede parecer un giro; el cuadrante los distingue (el espejo Z de
  la tapa inferior mueve el cuadrante de lado x; un giro lo movería a otra
  esquina). `QtQuick.Shapes` es OPCIONAL aquí también (patrón HullRadial,
  ADR-022): `CapArrow.qml` se carga tras un `Loader`; sin el módulo la tapa
  degrada a `CapColor` plano y avisa **una vez**. Con `DebugOverlay` activo
  las tapas se pintan SIEMPRE en modo Arrow (diagnóstico sin tocar el valor
  guardado). Fijado en su momento con píxeles por el gate retirado (sección P de trucos; tabla de
  centroides por tapa y yaw).

Transparencia y contenido:

- `CapOpacity` es **Int 0–100** (como `DimWhileRotatingAmount`), no Double: un
  helper de `constants.js` lo pasa a 0..1 (`capOpacity`). Los resolvedores
  `capContent` / `capGradientType` / `capImageFit` caen a los **defaults de la
  tabla** cuando el valor guardado está fuera de rango (el patrón
  `backgroundMode` / `imageFit`).
- Los Enum se guardan como **entero** en kwinrc (regla KConfigXT: un string
  rompe el entorno, `GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT`); grupo
  `[Effect-kube-effect]`.
- Imagen **local** obligatoria (mismo filtro que `backgroundImageSource`): el
  compositor no descarga contenido al activarse. Si la imagen no existe o
  falla, la tapa cae a `CapColor` y avisa **una vez** (el patrón del vídeo de
  fondo).
- **Fuera de alcance (todavía no)**: vídeo como contenido de tapa, figuras
  animadas. Se recoge en §7.

## 3. Casco (espacio alrededor) — configurable

El casco es la ZONA (el espacio que rodea al sólido). Se pinta de varias formas
(modos). **SkyBox no es un modo aparte**: es la variante de "Imagen" con una
panorámica 360.

| Modo (`Background`)    | Qué pinta                                                                                                                                                                                                                                                                                   | Claves reales (tipo, rango, default)                                                                                                                                                                                                                                   |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Color** (0, default) | Un color sólido                                                                                                                                                                                                                                                                             | `Background` Enum; `BackgroundColor` Color, default `#1b3fd8`                                                                                                                                                                                                          |
| **Image** (1)          | Imagen de fondo. Si el mapeo resuelve equirect **y** gira con el centro es **SkyBox** (entorno 360); si no, capa plana fullscreen estática                                                                                                                                                  | `SkyBox` Url (vacío = sin imagen); `BackgroundImageLayout` Enum (ver abajo); `BackgroundImageRotate` Bool default true; `BackgroundColor` actúa de color de respaldo                                                                                                   |
| **Gradient** (2)       | Degradado de dos colores sin shaders (Rectangle + Gradient QML). Tipos: vertical (arriba→abajo), horizontal, radial (real con Shapes; **opcional**: sin el módulo cae al lineal y avisa una vez)                                                                                            | `Background` Enum; `BackgroundGradientType` Enum (ver abajo); `BackgroundColor` Color `#1b3fd8`; `BackgroundColor2` Color `#ff8a00`; `BackgroundGradientStop` Int 0–100, default 50 (posición del corte: 0 = todo color2 salvo borde, 100 = transición hasta el final) |
| **Video** (3)          | **Vídeo** de fondo, igual que una imagen con otra fuente: equirect **y** girando = panorama 360 animado en una cúpula (ADR-020); Flat **o** sin girar = capa plana fullscreen con el ajuste. Requiere el módulo opcional QtMultimedia; sin él se pinta `BackgroundColor` y se avisa una vez | `BackgroundVideo` Url (vacío = sin vídeo; solo `file:`); `BackgroundImageLayout` / `BackgroundImageFit` / `BackgroundImageRotate` (compartidas con la imagen); `BackgroundColor` de respaldo                                                                           |
| (arena, futuro)        | Atenuación global del casco (0 = sin atenuar, 1 = negro)                                                                                                                                                                                                                                    | (sin clave aún) `CascoDim` reservado                                                                                                                                                                                                                                   |

- `BackgroundColor` (#1b3fd8 azul) y `BackgroundColor2` (#ff8a00 naranja) son los
  defaults **nuevos** de `main.xml`, elegidos para que el degradado se note de un
  vistazo.
- Enum `BackgroundImageLayout`: `Equirect` (forzar 360) / `Flat` (forzar plano). Ya no existe `Auto`: el usuario elige explícitamente si la imagen es panorámica o plana. La **clave** se renombró a propósito (antes `BackgroundImageMapping`): kwinrc guarda el índice, así que un valor viejo queda huérfano y se ignora en vez de reinterpretarse como `Flat`.
- `BackgroundImageFit` (Enum, default `Cover`): `Cover` / `Contain` / `Stretch`. Solo aplica a lo que va plano (imagen plana, equirect sin rotación, y el vídeo plano); decide cómo encaja en pantalla.
- `BackgroundImageRotate` (Bool, default `true`): solo aplica al mapeo equirect. `true` = entorno 360 que gira con el centro (SkyBox); `false` = capa plana estática fullscreen que no rota al mover la cámara. Compartida por imagen y vídeo.
- **Vídeo** (`Background=Video`, índice 3): el vídeo se trata **exactamente como una imagen** con otra fuente. `BackgroundVideo` es un Url local (`file:`; una URL de red se ignora) y el mapeo/ajuste/giro son las mismas tres claves de la imagen, en un grupo compartido del KCM («Imagen o vídeo: cómo se muestra»). Reproduce en bucle, sin sonido y **solo con el efecto visible** (pausa al desactivar, reanuda al activar). En la variante 360 el `BackgroundImageFit` **no aplica**: el `VideoOutput` fuerza el fotograma completo (Stretch) porque la esfera es la que envuelve; el ajuste solo manda en la capa plana. Atenuación al girar: velo 2D si va plano, esfera-velo negra si va como 360 (el entorno no puede muestrear un `VideoOutput`: ADR-020). **Dependencia opcional** `QtMultimedia`: si el módulo no está instalado, el vídeo se sustituye por `BackgroundColor` y el efecto sigue funcionando (ver §5.1).
- Solo se aceptan recursos **locales**: la imagen admite `file:` o `image:`, el vídeo (`BackgroundVideo`) solo `file:`; una URL de red se ignora en ambos casos (el compositor no descarga contenido al activar el efecto).
- Un camino **sin esquema** debe ser **absoluto**: uno relativo se resolvería contra el directorio de trabajo del compositor, que el efecto no define. Y cualquier segmento `..` descarta el recurso (camino de subida), también dentro de `file:` y de `image:`. Es **defensa en profundidad contra un kwinrc editado a mano, no una frontera de seguridad**: quien escribe `[Effect-kube-effect]` ya controla la sesión, y una ruta absoluta a cualquier fichero legible sigue aceptándose (eso es justo lo que escriben los selectores del KCM). Las reglas viven en `localSource()` (`constants.js`), compartidas por imagen, vídeo y `CapImage`.
- **KCM genérico con UI dinámica, sin C++**: `kcm_kwin4_genericscripted` solo carga
  `config/main.xml` y `config.ui` con QUiLoader; no hay `config.qml` ni lógica propia y
  `KConfigDialogManager` no admite dependencias entre entries. La pestaña Background usa un combo
  `kcfg_Background` + un `QStackedWidget` con una página por modo (en orden del enum) y una
  conexión de Qt Designer (`<connections>`: `currentIndexChanged(int)` → `setCurrentIndex(int)`)
  que QUiLoader recrea: al cambiar el modo solo se ven sus opciones. Un `kcfg_<Entry>` = un único
  widget, así que `BackgroundColor` (color sólido, primer color del degradado y respaldo de la
  imagen) va fuera del stack y siempre está visible.
- Al desactivar el efecto no queda nada pintado: el casco (color, degradado o imagen) se dibuja en
  la escena del efecto, no en el color de la ventana, y desaparece con él.
- Enum `BackgroundGradientType`: `LinearVertical` (0, default, arriba→abajo) / `LinearHorizontal` (1) / `Radial` (2, centrado). Enum = entero en kwinrc (grupo `[Effect-kube-effect]`).
- **Radial sin shader**: se implementa con `QtQuick.Shapes.RadialGradient` (expone `centerX/centerY/centerRadius/focal*` y `stops` en Qt 6.12); deja de caer a vertical. **No** hay tipo cónico/circular. No se inventan shaders ni C++.
- **Shapes pasa a ser opcional** (ADR-022): el radial vive en `HullRadial.qml`, cargado con `Loader` desde `HullGradient.qml`. Si el módulo `QtQuick.Shapes` falta, solo ese `Loader` falla: el degradado cae al lineal existente y se avisa **una vez** por log. Antes el import era dependencia dura de TODO el efecto (sin Shapes no había ni placeholder); las features `background-color`/`background-gradient`/`background-gradient-rotation` pasan a `requires: []` en `features.json`.
- `BackgroundGradientRotation` (Enum, default `Fixed`, solo casco degradado):
  `Fixed` (0) no gira; `FollowCube` (1) gira el degradado con el yaw del cubo;
  `FollowCubeInverse` (2) gira en sentido contrario. La rotación lineal es un
  `Rotation` sobre un `Rectangle` sobredimensionado (no se recrean objetos por
  frame). En `Radial` no se gira (un radial centrado es simétrico): se desplaza el
  **punto focal** sobre un círculo de radio `0.25 · max(w, h)`; con `Fixed` el foco
  queda en el centro.
- **SkyBox** = casco con imagen 360 equirectangular (entorno que envuelve la escena y gira con el centro). **Vídeo 360** = su versión animada: una esfera vista desde dentro con el `VideoOutput` como `baseColorMap` (Qt rechaza un `Texture.sourceItem` como `lightProbe`; ADR-020).
- Nombres antiguos del spec (`CascoColor`, `CascoColor2`, `CascoGradientType`, `CascoMode`): equivalen a `BackgroundColor`, `BackgroundColor2`, `BackgroundGradientType`, `Background`. Se documentan con las claves reales para no romper compatibilidad con kwinrc existente (`Background=0/1/2` conserva su significado; el índice 1
  pasó a llamarse `Image`).
- El casco se ve alrededor del sólido y por los huecos entre caras.
- No es la superficie del sólido (esa no existe).

## 4. Interior — objetos decorativos

- Un **solo objeto** dentro del sólido, elegido por `InteriorSource` (selector
  explícito del KCM, ADR-030 enmendado): `Off` (default) / `Model` (archivo) /
  `Image` (imagen 2D) / `Shape` (forma de fábrica). Las demás fuentes conservan su
  valor pero **no se pintan**: el combo del KCM cambia un `QStackedWidget` y solo
  muestra los controles de la fuente activa (nada de tres selectores que parecen
  acumulables). Con `Off` (o la fuente elegida sin fichero/valor) no existe ningún
  nodo (paridad con el cubo virgen).
- Fuentes: archivo glTF/OBJ del usuario (§4.1, ADR-029), **imagen 2D** (§4.3) y
  **presets procedurales** (§4.2, ADR-030) — exactamente una activa por
  `InteriorSource`. El vídeo interior queda para fase posterior.
- Funciona con **1 o más escritorios**. El eje Z lo rige `InteriorSide`
  (default `Auto`): el objeto vive **dentro del volumen** y se ve por los huecos
  entre caras y mientras gira — decisión del usuario (2026-11-29) tras medir que
  el flotado delantero sale la silueta en la vista lejana; las caras vírgenes
  siguen opacas y `FaceOpacity` ya permite verlas a medio cerrar. En la hoja
  (1-2) `Auto` queda **detrás** del plano, pegado con un gap fijo (la regla
  original). `Front` es el flotado opt-in sobre la cara actual (en frame Solid
  sigue el azimut del escritorio actual, no el slot 0).
- Posición y tamaño por anclas y offsets relativos al volumen interior (§4.4).
- Capacidad futura sin implementar: objeto 3D con animación propia compleja
  (p. ej. planetas orbitando) y vídeo como objeto interior.

### 4.1 Modelo del usuario (ADR-029)

Primer objeto interior implementado: **el propio usuario elige un modelo 3D desde su
disco**. No hay catálogo, ni descarga, ni conversión, ni compilación: el KCM pone un
selector de fichero y el efecto lo carga tal cual.

- `ModelFile` (Url, default vacío = apagado): el usuario pulsa «Examinar…» y elige el
  fichero. Vacío ⇒ no se carga nada ni se crea el nodo (cero coste para quien no lo use).
- **Solo ficheros locales**, con el mismo filtro que la imagen de fondo y la imagen de
  tapa (`localSource`): `file:` o ruta absoluta sin esquema. Un `http(s):`/`qrc:` se
  descarta — el compositor no descarga contenido al activarse (§2.2, misma regla).
- **Formatos aceptados**: `.glb`, `.gltf` y `.obj`, leídos **en runtime** por
  `RuntimeLoader` (`QtQuick3D.AssetUtils`). Nada de `.fbx`/`.dae`/`.stl`: el cargador de
  runtime de Qt no los soporta, y tampoco lo hace `balsam` sin pasos extra.
- **El modelo es responsabilidad del usuario** (decisión explícita del ADR-029): que salga
  de Sketchfab/Poly Haven/Fab y lo exporte él. Lo que Qt **no** puede leer, medido en
  Qt 6.12 con ficheros generados por `gltf-transform`:
  `KHR_draco_mesh_compression`, `EXT_meshopt_compression` y `KHR_mesh_quantization`
  devuelven `RuntimeLoader.Error` (y `balsam` no saca ninguna malla de ahí tampoco).
  Los glTF **sin comprimir** sí cargan (`KHR_materials_unlit` incluido).
- `ModelScale` (Double 0.05–50, default 1.0) es un **multiplicador** del auto-ajuste, no
  una escala absoluta: el efecto mide `bounds` del modelo y lo encoge/crece para que quepa
  dentro del sólido (60 % de la altura interior). Así un modelo en metros (1.7) y uno en
  unidades de 400 quedan visibles sin que el usuario calcule nada. Con `bounds` todavía
  inválido (antes del primer frame renderizado) el nodo permanece invisible.
- **Degradación**: el `import QtQuick3D.AssetUtils` vive aislado en `InteriorModel.qml`,
  cargado con `Loader`. Si el módulo falta, solo ese Loader falla; el cubo se pinta igual.
  Si el fichero está mal o es ilegible, se avisa **una vez** con el `errorString` de Qt
  (así el usuario ve que su `.glb` venía comprimido con Draco) y no se pinta nada.
- Rotación: el modelo cuelga del sólido; con `InteriorFrame=Solid` (default) gira
  con él y con `View` queda fijo al observador (§4.4, ADR-030).
- Sin `native/`: la feature es 100 % QML (`native: false` en `features.json`).

### 4.2 Presets de fábrica (ADR-030)

Unificados con el interior en **un solo tab Interior** del KCM: la forma de fábrica es
un objeto interior más (grupo «Forma de fábrica»), no una pantalla aparte — presets e
interior describen lo mismo.

Figuras 3D **procedurales**, construidas con las mallas built-in de `Model`
(`#Cube`, `#Sphere`, `#Cylinder`, `#Cone`, `#Rectangle`,
autoradas en 100 unidades) — sin assets en el paquete ni licencias. El toro es la
excepción: no hay built-in, vive en `QtQuick3D.Helpers.TorusGeometry` aislado tras
su propio Loader (patrón CylinderArcMesh); sin Helpers cae a `#Cube` y avisa una
vez. `RuntimeLoader` sigue existiendo solo para el archivo del usuario:

- `InteriorObject` (Enum): `Off` (default) / `Cube` / `Sphere` /
  `Cylinder` / `Cone` / `Torus` / `Plane`. Solo formas sueltas:
  planetas y mini-cubo compuestos quedan para fase posterior.
- Tamaño: la dimensión característica de cada forma se auto-ajusta a 60 % de la altura
  interior y `ModelScale` la multiplica — el mismo pipeline del §4.1, una sola
  clave de tamaño.
- Los built-ins están autorados en 100 unidades y centrados en el origen — salvo
  `#Cone`, cuya base nace en el origen: el efecto lo re-centra (-50 unidades
  locales por la escala) para que anclas y auto-ajuste midan el volumen real.
- `InteriorColor` (Color, default `#7FD4FF`): material de todas las
  primitivas (el archivo trae sus materiales).
- `InteriorSpin` (Bool, default false): rotación propia lenta (12 s/vuelta sobre
  Y) de **la fuente activa que sea** (ADR-030 enmendado 2026-12-01): cada fuente
  tiene su instancia de `SpinNode` (`shapeSpin`, `imageSpin`, el `spinNode` del
  `InteriorModel`): la animación nunca va sobre el nodo con `rotation` enlazada
  (el binding gana y la animación no se ve — medido), y el nodo de giro es un
  único componente compartido en vez de tres copias. Con billboard el giro convierte la imagen en
  tarjeta que da la vuelta; apagado, el objeto solo gira con el sólido.
- Luz: `InteriorLightYaw` (Int −180..180, default 20) e
  `InteriorLightPitch` (Int −90..90, default −35) orientan la
  `DirectionalLight` del interior (desde dónde alumbra). Solo la notan los
  materiales iluminados (formas y archivo); caras e imagen son NoLighting.
- Iluminación: el preset lleva un `DirectionalLight` único que solo existe con el
  interior activo (las caras son NoLighting; nadie más lo nota).

### 4.3 Imagen 2D interior

- `InteriorImage` (Url, default vacío): imagen dentro del volumen, no en la cara.
  Mismo filtro local que el resto (`localSource`: `file:`/`image:` o
  ruta absoluta; http se descarta). PNG con alpha soportado (material Blend).
- El aspecto nativo lo mide un `Image` oculto (lector de tamaño, nunca pinta):
  `QtQuick3D.Texture` no expone `width`/`height`, así que el Contain
  sin decodificar dejaría la imagen invisible, no estirada.
- Tamaño: Contain — alto auto-ajustado a 60 % de la altura interior con la proporción
  nativa, y `ModelScale` encima.
- `InteriorImageFacing` (Enum): `Billboard` (default, siempre de frente a la
  cámara) / `Rigid` (plano rígido en el frame). Combina libremente con el frame.

### 4.4 Posición: anclas, offsets y frame

Todo se mide en el volumen interior del sólido y aplica igual al archivo, la imagen y
el preset:

- `InteriorAnchorX` (Enum, default `Center`): `Center` / `Left` /
  `Right` — base horizontal en el centro o en la pared interior (a un radio
  `halfX` del eje: apotema en polígono, `R` en tambor, `W/2` en hoja).
- `InteriorAnchorY` (Enum, default `Center`): `Center` /
  `Floor` / `Ceiling` — apoyado en la cara inferior o colgado de la
  superior (los planos `±H/2` de las tapas, los dibujen o no `CapTop`/`CapBottom`).
- `InteriorOffsetX`/`InteriorOffsetY` (Int −500..500) trasladan desde la
  ancla y **admiten negativos**. `InteriorOffsetXUnits`/`InteriorOffsetYUnits`
  (Enum) eligen unidad por eje: `Percent` (default; ±100 % = hasta la pared
  interior, se recorta a ±100) o `Pixels` (±500).
- `InteriorFrame` (Enum, default `Solid`): `Solid` = el offset vive en
  el frame del sólido (el objeto gira con él; `X` es el eje de la cara del slot 0;
  la imagen 2D aún billboarda por default). `View` = el bloque se rige por la
  rotación de la cámara, así que offsets y anclas son izq/der y arriba/abajo
  **del observador** y el objeto queda fijo en pantalla. `Fixed` (Quieto,
  pedido del usuario 2026-11-30) = soldado a los ejes locales del sólido con
  **todo follow de cámara apagado** (billboard y azimut del flotado incluidos):
  el objeto queda totalmente inmóvil y la única rotación posible es
  `InteriorSpin`.
- El eje Z lo fija `InteriorSide` (Auto/Behind/Front, §4): hoja = ±2·gap de
  `sheetGap`; sólido = centro del volumen (Auto/Behind, visible por huecos y al
  girar) o `faceDistance + mitad del objeto + pad` (Front), girado al azimut de
  la cara actual en frame Solid. Los offsets X/Y siguen en el plano de la cara.

## 4.5 Suelo con reflejo (ADR-031 enmendado 2026-11-30)

Vive en su propio tab **Reflejo** del KCM (no en Interior: es la escena, no el
objeto). Tapete horizontal fijo bajo la base del sólido (no billboard, no
sigue a la cámara) y **espejo real debajo**: el sólido reflejado es geometría,
no un truco de pantalla — correcto a cualquier ángulo (el problema de ángulos
que medimos con SSR).

- `Floor` (Bool, default false): con la clave apagada no existe plano ni
  nodos espejo (el Repeater del mirror model vacío) — paridad píxel con el
  cubo virgen.
- Espejo verdadero (técnica KUESA): `FloorMirror.qml` copia las caras
  volteadas sobre el plano del suelo (nodo con `scale (1,-1,1)` en
  `y = 2·planeY`) **reutilizando la Texture de captura de cada cara**
  (`CubeFace.mirrorTexture`): una captura, dos consumidores — cero
  work extra de thumbnails, cero pases post, cero QtQuick3D.Helpers. La imagen
  es el sólido exacto reflejado, alineado con su base a cualquier yaw/pitch.
- SSR descartado (medido en el anidado con `ExtendedSceneEnvironment.ssrEnabled`):
  las reflexiones de espacio de pantalla muestrean píxeles ya dibujados; con
  un objeto que llena la pantalla los rayos fallan — la banda del reflejo se
  trepaba por la cara en ángulos oblicuos y se cortaba cerca del horizonte.
- `FloorDistance` (Int 0–500 px, default 120): del plano de la tapa
  inferior (`-H/2`) al suelo (y del suelo al espejo, simétrico).
- `FloorSize` (Int 100–600 %, default 150): lado del cuadrado sobre el
  ancho de cara. El tapete debe cubrir la huella del espejo (la del sólido);
  con % pequeños la imagen asomaría fuera del suelo, con % grandes el plano
  llega bajo la cámara (la puerta de cámara lo oculta entonces).
- `FloorOpacity` (Int 0–100 %, default 60): transparencia del suelo —
  0 = ventana pura al espejo, 100 = tapete opaco (reflejo invisible). El
  cristal tintado amortigua además la imagen por debajo.
- `FloorIOR` (Double 1.0–3.0, default 1.5): fuerza de la imagen reflejada
  (aproximación Fresnel lineal: 1 = sin reflejo, 3 = espejo total; ningún
  material real pasa de 3). Va al alfa del material del mirror.
- `FloorColor` (Color `#101418`): tinte del cristal.
- Puerta de cámara: si la órbita baja del plano del suelo, el tapete taparía
  todo el cubo — con la cámara por debajo (`camera.position.y` <
  `planeY`+40) suelo y espejo se ocultan solos
  (`Cube.floorCameraY` enlazado desde ScreenView).
- Materiales: suelo Blend NoLighting con alfa `FloorOpacity`; mirror
  Blend NoLighting con `baseColorMap` = la Texture compartida de la
  cara y alfa `floorStrength(FloorIOR)`; ambos NoCulling (el scale
  negativo invierte el winding), `pickable false` (los clicks siguen
  siendo de las caras).

## 5. Activación y comportamiento

| Clave                  | Tipo   | Rango       | Default | Requerimiento                                                                                                                                                                                                                                                                                                                                                                        |
| ---------------------- | ------ | ----------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `BorderActivate`       | String | "1,7"       | vacío   | Bordes de pantalla (puntero) que activan el sólido (1=Arriba…8=ArribaIzq)                                                                                                                                                                                                                                                                                                            |
| `TouchBorderActivate`  | String | "5"         | vacío   | Igual, con toque                                                                                                                                                                                                                                                                                                                                                                     |
| `MouseInvertedX`       | Bool   | —           | false   | Invertir eje X del arrastre                                                                                                                                                                                                                                                                                                                                                          |
| `MouseInvertedY`       | Bool   | —           | false   | Invertir eje Y del arrastre                                                                                                                                                                                                                                                                                                                                                          |
| `CursorScreenOnly`     | Bool   | —           | false   | Dibuja el cubo solo en el monitor donde está el cursor al lanzarse; el resto de pantallas quedan normales. Sustituye al antiguo «casco por pantalla»; default `false` = todas las pantallas                                                                                                                                                                                          |
| `CubeFaceDisplacement` | Double | −500…500 px | 100     | Separación entre caras. 0 = caras pegadas; **negativo = se solapan** (el polígono encoge); positivo = huecos. **En cilindro (todos los counts, tambor y tambor de tres slots) es el hueco lineal entre arcos: los valores negativos se tratan como 0** (ADR-025/ADR-026 — g también rige R = 3(W+g)/2π con 1-2). La hoja plana (Polygon 1-2) no lo usa (su separación es `sheetGap`) |
| `DistanceFactor`       | Double | 0.5–5       | 1.75    | Distancia de la cámara al activar                                                                                                                                                                                                                                                                                                                                                    |

- Atajo por defecto: **Meta+K**. Se registra con `ShortcutHandler` → **KGlobalAccel**, y se
  cambia en **Preferencias del sistema → Atajos de teclado → KWin → «Toggle Kube Effect»**
  (estándar KDE). No se duplica en el KCM del efecto a propósito: `KGlobalAccel` guarda el
  valor en `kglobalshortcutsrc` y ese valor **pisa** al `sequence` del QML, así que una clave
  en `main.xml` sería una segunda fuente que nunca manda. El KCM solo muestra un aviso.
- Giro por arrastre del ratón y teclado; zoom por rueda **con límites**
  (ADR-022): el radio queda entre `0.6 · safeViewRadius` y `8 · safeViewRadius`
  — el apotema del polígono o el **radio R del tambor** (ADR-026: con 1-2
  cilindros R es el del tambor de tres slots, 3(W+g)/2π), pinned positivo—.
  Nota honesta: la rueda **sí puede** meter la cámara dentro del sólido
  (hasta 0.6·R) — es posible a propósito: el cilindro muestra su interior
  por los huecos igual que el polígono (`NoCulling` siempre,
  ADR-023/ADR-025 pt.12; el overlap que eso dejaba ver ENCIMA de las
  frontales quedó resuelto en ADR-026, diagnosticable con `blend=`). Lo que los límites
  evitan es el fallo real: por debajo de `clipNear` las caras desaparecían,
  y a distancia absurda se perdía el sólido de vista.

## 5.1 Advanced (opciones avanzadas)

Estas claves viven SOLO aquí; no se reparten por otras pestañas. **Advanced es el
único sitio para opciones avanzadas.**

| Clave                    | Tipo | Rango | Default | Requerimiento                                                                         |
| ------------------------ | ---- | ----- | ------- | ------------------------------------------------------------------------------------- |
| `DimWhileRotating`       | Bool | —     | false   | Oscurece el fondo SOLO mientras el cubo gira; vuelve al soltar                        |
| `DimWhileRotatingAmount` | Int  | 0–100 | 40      | Cuánto se oscurece el fondo al girar (solo con `DimWhileRotating`)                    |
| `CursorScreenOnly`       | Bool | —     | false   | Cubo solo en el monitor del cursor al lanzarse; default `false` = todas las pantallas |
| `DebugOverlay`           | Bool | —     | false   | Muestra estado interno del efecto en pantalla (diagnóstico)                           |

Implementación (QML puro, sin C++):

- **Atenuar al girar**: cubre los **cuatro** modos de casco, pero no siempre
  con el mismo objeto:
  - **Color / Degradado / imagen plana** → un velo negro (`hullDim`) pintado
    entre el casco y la escena 3D, así que oscurece el fondo y no las caras.
  - **Imagen 360 equirectangular (SkyBox 3D)** → `SceneEnvironment.probeExposure`
    (brillo del entorno): el SkyBox lo pinta el entorno 3D, no la capa 2D, así
    que el velo no lo alcanza y ponerlo delante del `View3D` taparía las caras.
    Se enciende mientras «el cubo se mueve»: `CubeCameraController.busy` (arrastre
    con el puntero) **o** la animación de rotación (`Behavior on rotation`, que
    cubre flechas, activación y cambio de escritorio). El zoom con la rueda no se
    considera giro. Un `Behavior` de 120 ms funde tanto el velo como la exposición
    para que no parpadeen cuando el puntero se detiene un frame.
    Fórmula única en `constants.js`: `skyBoxExposure(enabled, rotating, amount)` =
    `1.0` (sin atenuar) si `DimWhileRotating` está apagado o el cubo no gira; si
    no, `1 - dimOpacity(...)` recortado a `[0, 1]` — la misma cantidad que el velo
    2D. Nunca se aplican los dos a la vez sobre lo mismo: con el SkyBox ya pintado
    el velo 2D queda apagado (solo cubre el color de respaldo mientras la sonda
    decodifica).
- **Vídeo de fondo (dependencia opcional)**: `Background=Video` necesita el
  módulo `QtMultimedia` (paquete `qt6-multimedia` en Arch). Sin él, el
  `HullVideo.qml` cargado por `Loader` queda en `Error`, se avisa **una vez** y el
  casco se pinta con `BackgroundColor`; el resto del efecto no se toca. Advanced
  lo explica en lenguaje llano («Vídeo de fondo (opcional)»).
- **Dónde está Kube Effect Plus**: el diagnóstico, las dependencias y la versión
  compilada viven en **Preferencias del sistema → Gestión de ventanas → «Kube Effect
  Plus»** (`kcm_kube_effect_plus`), que solo aparece si se compiló `native/`. El
  engranaje del efecto sigue abriendo el menú QML de siempre: compilar **no** cambia
  ese botón. La pestaña Advanced del menú QML agrupa las claves avanzadas y una
  sección plegable que remite a Plus; no duplica las opciones del nativo.

- **Overlay de diagnóstico** (`DebugOverlay`, ADR-023): ni `console.log/warn`
  llega al journal en este KWin ni `supportInformation` por D-Bus devuelve las
  propiedades QML (cadena vacía medida en KWin 6.8.3, 2026-11-25; ver trucos
  §D). El único canal visible es pintar: con la clave activada, un texto rojo
  monoespaciado sobre el cubo muestra el estado vivo — fondo (modo, equirect,
  skybox listo), vídeo (wanted/ready/painted + `mediaStatus`), atenuación
  (`cubeMoving`, exposición), cámara (yaw/pitch/radio), geometría (caras,
  tick, distancia, cos por cara) y pantalla (nombre de la escena, del cursor,
  si pinta aquí). Máximo 2 líneas. El yaw y el pitch solo se descomponen del
  cuaternión con el overlay activo (mismo gateo que el yaw del degradado).

- **Pantalla del cursor**: al activar se captura la pantalla bajo el puntero con
  `KWinComponents.Workspace.screenAt(KWinComponents.Workspace.cursorPos)` (API
  QML de `org.kde.kwin`, disponible en KWin 6.8) y se guarda su nombre. Cada
  `SceneView` compara `SceneView.screen.name` con ese nombre: la que no
  coincide no pinta nada y deja ver el escritorio en vivo. **Limitación**: la
  pantalla se fija en la activación; si el puntero se mueve con el cubo abierto,
  el cubo no salta de monitor hasta la siguiente activación. Si un KWin no
  tuviera `screenAt`, la aproximación es la pantalla de la ventana activa
  (`Workspace.activeScreen`) — TODO: revisar en cada subida de Plasma.

### 5.2 KCM «cockpit» sin compilar (config.ui)

El menú genérico enlazado (`kcm_kwin4_genericscripted`) no tiene lógica propia: todo
control dinámico se hace con widgets QtWidgets puros + `<connections>`
señal→slot entre widgets existentes, sin plugins ni compilación:

- **Barra + número**: cada offset/luz/suelo es un `QSpinBox` `kcfg_` (el gate
  enlaza UNA entrada por widget) acompañado de un `QSlider` o `QDial` mudo
  sincronizado BIDIRECCIONAL por connections (`valueChanged(int)` →
  `setValue(int)` en ambos sentidos). Sin loops: `setValue` con el mismo valor
  no emite señal. Medido con QUiLoader: slider→spin, dial→spin y spin→slider
cuadran y el clamp a [minimum,maximum] coincide con el del schema.
- **Diales**: luz lateral (`wrapping`, −180..180) y altura (−90..90) — QDial puro
  (hereda QAbstractSlider: mismas señales que el slider).
- **Requisito**: las claves enlazadas a slider/dial son **Int**
  (QAbstractSlider solo maneja enteros): `InteriorOffsetX/Y`,
  `InteriorLightYaw/Pitch`, `FloorDistance/FloorSize/FloorOpacity` pasaron de
  Double a Int (feature sin publicar: sin valores guardados que reinterpretar).
- **Orden de tabs**: Forma → Fondo → Apariencia → Ventanas → Interior → Reflejo
  → Entrada → Avanzado (Ventanas dejó de separar Fondo de Apariencia). Dentro de
  Interior: Objeto → **Posición** (antes enterrada al final) → Luz.

## 6. Configuración (referencia)

Enum `Shape`: `Polygon` (0, default) / `Cylinder` (1) (ADR-025; tabla y
helper `shape()` en `constants.js`). El número de escritorios manda:
1 → hoja simple con giro limitado a ±80° (Polygon) o **tambor de tres slots
con 2 huecos** — cara en 0°, giro libre (Cylinder); 2 → hoja doble cara con
giro completo (Polygon) o **tambor de tres slots con 1 hueco** — caras en
0° y 120°, giro libre, tick 120° (Cylinder); 3+ → polígono o tambor
cilíndro elegido (ADR-024/ADR-025/ADR-026; el placeholder quedó retirado).

Enum `Background`: `Color` (0, default) / `Image` (1) / `Gradient` (2) / `Video` (3,
añadido al final para no reinterpretar los valores guardados). El índice 1 se
llamaba `SkyBox`; kwinrc guarda el entero, así que el valor no cambia.
Enum `BackgroundImageLayout`: `Equirect` / `Flat` (sin `Auto`: el usuario elige explícitamente). `BackgroundImageFit`: `Cover` (default) / `Contain` / `Stretch` (imagen plana, incluido equirect sin rotación).
`BackgroundImageRotate`: Bool, default `true` (solo aplica a equirect).
Enum `BackgroundGradientType`: `LinearVertical` (0, default) / `LinearHorizontal` (1) / `Radial` (2).
Enum `BackgroundGradientRotation`: `Fixed` (0, default) / `FollowCube` (1) / `FollowCubeInverse` (2); solo el degradado.
Enum `InteriorObject`: `Off` (default) / `Cube` / `Sphere` / `Cylinder` / `Cone` / `Torus` / `Plane` (presets procedurales, §4.2/ADR-030).
Enum `CapContent`: `Color` (0, default) / `Gradient` (1) / `Image` (2).
Enum `CapGradientType`: `LinearVertical` (0, default) / `LinearHorizontal` (1) / `Radial` (2).
Enum `CapImageFit`: `Cover` (0, default) / `Contain` (1) / `Stretch` (2).
`CapOpacity` es Int 0–100 (no Double); el helper `capOpacity()` de
`constants.js` lo pasa a 0..1. Los Bool `CapTop` / `CapBottom` (default false)
habilitan cada tapa por separado.
`ModelFile` es Url (default vacío = interior sin modelo) y `ModelScale` es Double
0.05–50 (default 1.0, **multiplicador** del auto-ajuste por `bounds`): ADR-029 y
§4.1. El resto del interior (§4.2–4.4, ADR-030): `InteriorImage` (Url vacío);
`InteriorObject`, `InteriorFrame`, `InteriorAnchorX`, `InteriorAnchorY`,
`InteriorOffsetXUnits`, `InteriorOffsetYUnits`, `InteriorImageFacing` y
`InteriorSide` (Auto/Behind/Front) e
`InteriorSource` (Off/Model/Image/Shape — el selector exclusivo cuyo índice guía
el `QStackedWidget` del KCM) (Enums; default el primer choice de cada tabla);
`InteriorOffsetX` y `InteriorOffsetY` (Int −500..500, default 0);
`InteriorColor` (Color `#7FD4FF`); `InteriorSpin` (Bool false); e
`InteriorLightYaw`/`InteriorLightPitch` (Int −180..180 default 20 / −90..90
default −35, la dirección de la luz interior). Helpers `modelSource()` /
`modelScale()` / tablas y resolvers `Interior*` en `constants.js`.

Suelo (§4.5, ADR-031 enmendado): `Floor` (Bool false); `FloorDistance` (Double
0..500 default 120); `FloorSize` (Int 100..600 default 150); `FloorColor`
(Color `#101418`); `FloorIOR` (Double 1..3 default 1.5, fuerza de la imagen);
`FloorOpacity` (Int 0..100 default 60, transparencia del cristal). Resolvers
`floor*()` (incluido `floorStrength()`) en `constants.js`. El espejo es
geometría: `FloorMirror.qml` copia las caras volteadas reutilizando la Texture
de cada cara (cero Helpers, cero pases); el plano vive en `Floor.qml` (solo
QtQuick3D core).

Las claves exactas y sus defaults para el MVP están en
`package/contents/config/main.xml`. El config arranca con el del cubo virgen y
crece a medida que se implementan las features de este spec.

Existe además **Kube Effect Plus**, un **módulo nativo opcional**
(`kcm_kube_effect_plus`, «Kube Effect Plus»), compilado bajo demanda desde
`native/` (y desde `package/contents/native/` en la copia instalada). El menú QML
(`config.ui` vía `kcm_kwin4_genericscripted`) **siempre funciona solo**, sin
compilar nada; el KCM nativo añade diagnóstico, comprobación de dependencias y
`reconfigureEffect`.


## 8. Estructura de módulos QML (refactor 2026-11-29, sin cambio de comportamiento)

Los archivos raíz habían crecido hasta mezclar responsabilidades. Este refactor
los separa por módulos; **ninguna key, default ni comportamiento del render
cambia** (mismas claves de main.xml, mismos helpers de `constants.js`, mismos
gates). Reglas vigentes:

- `ScreenView.qml` queda como raíz de escena: resolución de flags, opacidades
  animadas, `View3D` (entorno + cámara + headlight + `Cube` con el wiring crudo
  de `effect.configuration`, exigido por `check-layers.py`), entrada y
  `Connections`. El casco 2D pasa a `HullBackground.qml` (sonda del skybox +
  color + degradado + imagen plana + vídeo con su máquina de estados y su
  diagnóstico), el HUD del DebugOverlay pasa a `DebugHud.qml` (construye las
  dos líneas a partir de `cube` + escalares), y el domo de vídeo 360 pasa a
  `VideoDome.qml` (las dos esferas, dentro del `View3D`). Los estados de cámara
  (close/distant, radios, azimut objetivo y flechas) se mudan a
  `CubeCameraController.qml` como valores por defecto del propio controlador;
  `ScreenView` solo pasa `cube` + los límites.
- `WindowLayers.qml` queda con el modelo de orden (rank/revision/layeredIds),
  la placa y los accesores del gate; el delegado quad (materiales, recorte,
  losa, medición) pasa a `LayerQuad.qml`, y los diagnósticos a `LayerMarker.qml`
  y `LayerDash.qml`. El oráculo de `check-layers.py` sigue leyendo la misma API
  (`quadAt/markerAt/dashAt/plate*`).
- `Cube.qml` queda con la geometría (hoja/polígono/tambor) y el wiring de
  capas; las tapas pasan a `CapsPair.qml` (malla + dos `Cap` + aviso de
  imagen, las mismas propiedades).
- `constants.js` se minifica con helpers internos compartidos (`pick`,
  `percent01`); **todas** las funciones exportadas y las tablas de enum
  (mirradas por `check-schema.py`) se conservan con su semántica exacta.
- `config.ui` se minifica quitando los comentarios largos y el `geometry`
  por defecto; cada widget `kcfg_*`, celda, tooltip y `<connection>` se
  conserva tal cual (lo verifica `check-ui.py`).
- `layerGeometry.js` y `capGeometry.js`/`arcGeometry.js` NO se parten: son
  módulos puros con un solo responsable y el oráculo de Python los espeja
  función a función; partirlos solo añade imports.
- Todo sigue siendo **QML/JS nativo** de Qt 6 / KWin: sin dependencias nuevas
  ni de terceros.
- Pestaña **Windows**: la feature de capas vive entera aquí (activador, paso,
  opacidad al girar, coste LOD, velo, grosor, canto y su recorte con stack
  Pixels/Percent). Ninguna `<connections>` cruza pestañas: todo lo que se
  habilita o sincroniza está junto a su activador.


## 7. Fuera de alcance (y por qué)

- **Deformación no desarrollable** (curvar el contenido sobre una superficie con
  K>0): exige shader/teselación y distorsiona el texto. Incluye cualquier forma
  que no sea un plano o un cilindro.
- **Reflexión real de ventanas**: necesita un nodo espejo con shader.
- **Framebuffer por escritorio (workspace stream)**: KWin no lo expone.
