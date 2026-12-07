# IA de acuarios 3D + flora + fondo marino — investigación

Fuentes: Reynolds Boids (https://www.red3d.com/cwr/boids/, https://doi.org/10.1145/37401.37406), OpenSteer (https://opensteer.sourceforge.net/), demo Three.js Genex (https://genex.games/fish-simulation), Abyssal Garden (https://github.com/Noniv/abyssal-garden), Unity Fish School AI (https://assetstore.unity.com/packages/3d/characters/animals/fish/fish-school-ai-tropical-aquarium-set-404730), Quaternius (https://quaternius.com/, https://quaternius.itch.io/lowpoly-animated-fish), Kenney Nature (https://kenney.nl/assets/nature-kit), Poly Pizza (https://poly.pizza/).

## 1. IA de peces (añadir al Boids actual, n<=24 CPU)
A. Wander suave: forward + 0.35*vec3(sin(phX+t*0.37), sin(phY+t*0.23), cos(phZ+t*0.31)); amp 0.25–0.40, freq 0.20–0.45 Hz, fase estable por pez; NUNCA random por frame; peso 0.25–0.40.
B. Lookahead paredes: lookahead=clamp(speed*0.45,0.20,0.70); future=pos+norm(vel)*lookahead; repulsión en future; anticipación 0.35–0.55 s; alerta 0.12–0.25 del volumen; wallWeight=smoothstep(alert,0,d); peso 1.3–1.8 (cerca 2.5–4.0); cohesión baja a 0.10 en evasión.
C. Bandas de profundidad: preferredDepth rand(0.25,0.75), depthAmplitude rand(0.08,0.20); targetY=preferred+amp*sin(ph+t*f); fondo 0.20–0.40 vel 0.65–0.90; medio 0.35–0.70 vel 0.80–1.15; superior 0.60–0.85 vel 0.90–1.30; bandas suaves que se cruzan.
D. Startle ocasional: 1 evento/30–60 s por pez, dura 0.25–0.45 s, vel ×1.4–1.8, dirección tangente+giro leve, cooldown 5–8 s; no reinicia el cardumen.
Pesos: separation 1.35, alignment 0.65, cohesion 0.30, wander 0.30, depth 0.20, wall 1.60 (crítico wall 3–4, coh 0.10).
Velocidad/giro por especie: speed=base*rand(0.85,1.15); maxTurnRate pequeño 3–4 rad/s, medio 2–3, grande 1.2–2.2; angleStep=min(angleBetween, maxTurnRate*dt); no rotation=desired directo.
Anti-jitter: dead zone accel<0.01–0.03 conserva velocidad; speed>=speciesMin; collisionRadius=fishRadius*1.15 (grandes ×1.2–1.4); separación anticipada predictedDelta=delta+relVel*0.25; rejilla espacial existente; 30 Hz dt=min(raw,0.05); aleatoriedad con fase/semilla/frecuencia persistentes.

## 2. Flora submarina
Assets CC0 ya descargados en ~/peces/flora/: grass1-3, rock1-3, bush1, flower, flower2, mushroom (Quaternius).
grass1-3: pastos en grupos 3–7, clusters junto a rocas/coral, scale 0.7–1.3, azimut aleatorio, tinte #3F7F72–#6FAF83.
rock1-3: anclajes de clusters, grupos 2–5, scale 0.7–1.5; no en trayectoria central salvo evasión de obstáculos.
bush1: coral blando, scale 0.6–1.1, verde oscuro/azul verdoso, pocos.
flower/flower2: anémonas, scale 0.5–0.9, magenta/naranja/amarillo/coral, máx 2–4, sin timers individuales.
mushroom: esponjas/corales de copa, tonos marinos desaturados, junto a rocas.
coral-reef/lettuce-coral: piezas principales, scale 0.75–1.25, azimut aleatorio, agrupadas junto a roca/esquina.
Sway barato (rotación de nodo padre, pivote en la base, senos desfasados): grass amp 0.06–0.14 rad freq 0.35–0.70 Hz; bush 0.03–0.08 / 0.20–0.45; kelp alto 0.08–0.18 / 0.12–0.30; coral rígido 0–0.03 / 0.10–0.20; anémona 0.05–0.12 / 0.25–0.50. angleX=A*sin(t*f+ph); angleZ=A2*cos(t*f*0.83+ph2).
Placement: 60% fondo/laterales, 25% esquinas/rocas, 10% media, 5% alto; 3–5 clusters de 2–4 piezas; altura variada; sin simetría perfecta. Reflejo = misma geometría transformada (follower), sin segunda simulación.

## 3. Fondo marino
P1 textura arena tileable 512/1024 con ripples grandes, variación de color baja, tinte #8C7353–#B59B72.
P2 caústicas baratas: plano transparente sobre seabed, opacity 0.08–0.18, scroll lento de textura; o dos planos cruzados con opacityA=0.06+0.05*(0.5+0.5*sin(t*0.7)), opacityB=0.06+0.05*(0.5+0.5*sin(t*0.53+2)).
P3 rocas 6–12 en clusters, 3 tamaños (0.4–0.7 / 0.8–1.2 / 1.3–1.8), rotación/escala variadas. Conchas/estrellas solo si assets libres ya existen.
P4 relieve suave 3–8% H opcional (secundario; textura+rocas mejor coste/beneficio).
P5 debris 3–8 piezas estáticas cerca de rocas/esquinas, sin update por frame.

## 4. Optimización
Mantener: 1 InteriorModel/pez, 1 Boids CPU líder, espejo follower geométrico sin Timer propio.
Frecuencias separadas: Boids 30 Hz; animación glTF 30–60; sway flora 15 Hz (interpolar entre updates); burbujas 20 Hz; caústicas 8–10 Hz; estáticos solo init; espejo sin simulación.
Culling: freeze Boids/burbujas/sway/clips si la cara no se dibuja; al volver dt limitado.
Pools: burbujas ya; aplicar a flora dinámica/debris/startle (estados reutilizados)/caústicas (2 holders persistentes). Sin crear/destruir nodos en nado normal.
Flora estática comparte mesh/material/textura por grupo (grassGroup/rockGroup/coralGroup); material nuevo solo si tinte imprescindible.
LOD: desactivar animaciones antes que cambiar modelos; reflejo lejano solo transform+material.
No recomendado ahora: Boids GPU, instancing de peces animados, obstáculos físicos complejos, shaders propios, segunda simulación espejo, random por frame, animar cada modelo de flora individualmente.

## Priorización
P0: wander suave, lookahead paredes, turn-rate, bandas profundidad, Boids 30Hz dt limitado, sway grass/bush 15Hz, clusters flora, arena con ripples.
P1: startle, rocas agrupadas, 2º plano caústicas, velocidad por especie, sway off fuera de pantalla, tinte submarino, debris escaso.
P2 (solo si visual lo justifica): relieve seabed, LOD flora específico, más especies flora, curiosidad/food, caústicas 2 capas, obstáculos internos.