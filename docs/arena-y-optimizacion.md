# Arena física + optimización del acuario (QtQuick3D puro, sin shaders)

Conclusión ejecutiva:
1) Sustrato: ProceduralMesh ESTÁTICO 24×24 o 32×32, desplazado una vez con ruido determinista; una única textura CC0 compuesta.
2) NO mezclar dos materiales por altura en runtime (sin shaders no hay máscara práctica): componer textura offline.
3) Sombras falsas: 6–12 quads con PNG radial oscuro bajo flora/corales/grupos (alpha 0.15–0.35), atlas si se puede; nunca bajo peces.
4) Peces glTF animados: mantener modelos separados (instancing solo sirve a poses globales); limitar clips/lecturas/updates.
5) Reloj único para nado/sway/burbujas/cáusticas; frecuencias: pez ≤12 → 60–62,5 Hz; >12 → 30; flora 15–30; burbujas 20; cáusticas 10–15; revisión LOD 5–10.
6) Espejo: geometría/materiales reutilizados, ~doble de draws; cardumen reflejado = copia de pose, sin segunda simulación.
7) Presupuesto prudente: 50–160 draws original (100–320 con espejo), ≤150k vértices visibles, ≤2 texturas grandes por material, 1 reloj, 0 lecturas/frame, 0 allocations/frame, 24 peces máx (degradar a pose estática antes que subir geometría).

## A. Arena
Alturas: height = 0.70·noise(low) + 0.22·noise(mid) + 0.08·noise(high); displacement = height·(0.02–0.06)·H interior. Dunes 1–2 ciclos/ancho; ripples 4–8 ciclos, amplitud menor; 2 octavas bastan; suavizado en bordes para no salir de la tapa; generar 1×, no tocar positions por frame.
Comparativa: plano+textura (mínimo, sin silueta) < 16×16 (bajo) < 24–32×24–32 (recomendado, parallax/sombras) ; desplazamiento dinámico = alto coste, innecesario.
Mezcla húmedo/seco: mejor 1) textura combinada offline 2) PBR con humedad 3) base + quads alpha localizados; dos Model superpuestos solo si la mezcla es trivial (overdraw/orden de transparencia).
Ripples animadas: NO scrolling de relieve; relieve estático + textura estática; animar solo lámina de agua/cáusticas (periodo 8–15 s, opacity 0.05–0.15) o un quad transparente de ripples movido lentamente.
Debris/conchas: Poisson disk (distancia mínima) + clusters (6–10) + rechazo dentro de huellas de flora; escala ±15 %; rotación limitada; semilla fija. largeDebris 8–16, smallDebris 20–40, minDistLarge 0.8–1.2×diámetro, clusterRadius 1.5–3×. Estáticos → empaquetar en un .glb único o instanciar.
Assets CC0 (verificación por página/preview, no por medición de píxeles):
- Poly Haven Aerial Beach 02 (arena húmeda, manchas, ripples) — https://polyhaven.com/a/aerial_beach_02
- Poly Haven Coast Sand 04 (guijarros/conchas/coral) — https://polyhaven.com/a/coast_sand_04
- Poly Haven Coral Mud 01 (arena+grava) — https://polyhaven.com/a/coral_mud_01
- ambientCG Gravel 014 (parche arena/grava) — https://ambientcg.com/view?id=Gravel014
- Mantener damp_beach_sand si ya integra bien.
Cáusticas CC0 redistribuibles: no encontradas (Dual Heights = solo no comercial) → generar por PIL.

## B. Optimización
Reloj compartido con dt y fases (no una animación por objeto).
No allocations/frame: reutilizar arrays/estado, sin closures/map/filter/concat por tick, tabla precalculada de senos (256–512), índices numéricos, escribir propiedades solo si cambian perceptiblemente, separar estado de simulación y render.
Compartir Texture/materiales/geometría; no crear material por pez; evitar alpha salvo necesidad.
Instancing (Qt lo soporta; RuntimeLoader.instancing): flora/debris/conchas estáticos y peces solo-transformados; NO para animaciones independientes. No existe SceneLoadResult reutilizable en QtQuick3D (SceneLoader es Qt3D, deprecated).
ProceduralMesh: generar 1× y no mutar; Geometry C++ fuera (sin build); Model "#Cube"/quads para debris y sombras (0 lecturas).
Culling/LOD: Camera.frustumCullingEnabled (off por defecto; útil si mucho fuera de vista); LodManager por tamaño proyectado en px (no distancia): grande=animado completo, medio=simplificado/animación reducida, pequeño=estático/billboard, fuera=visible:false y sin update, espejo=pose estática.
Caching entre activaciones: KWin recrea la vista → no asumir caché interno: mantener 1 RuntimeLoader por asset, compartir datos parseados del .glb entre peces (evitar N×XHR), espejo sin segunda lectura, centralizar materiales/texturas en componente persistente.
Burbujas: pool 8–16, 1 material, 20–30 Hz, ocultar fuera del volumen. Flora: estática por defecto, sway solo en el original, 8–20 grupos, consolidar estáticos.
Referencias no trasladables: WebGL Aquarium y Boids GPU (instancing/shaders) — validan separar simulación/geometría/render.
Fuentes: https://doc.qt.io/qt-6/quick3d-instancing.html · https://doc.qt.io/qt-6/qml-qtquick3d-assetutils-runtimeloader.html · https://doc.qt.io/qt-6.8/qml-qtquick3d-helpers-proceduralmesh.html · https://doc.qt.io/qt-6/qml-qtquick3d-helpers-lodmanager.html · https://doc.qt.io/qt-6.8/qml-qtquick3d-camera.html · https://www.jasondavies.com/poisson-disc/ · https://webglsamples.org/aquarium/aquarium.html · https://genex.games/fish-simulation
Orden de optimización: 1 textura compuesta → 2 malla estática 24–32² → 3 reloj único → 4 pool burbujas → 5 materiales compartidos → 6 dormir fuera de vista → 7 instancing flora/debris → 8 reducir peces animados visibles → 9 reflejo estático → 10 LOD por tamaño proyectado.