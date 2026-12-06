# Olas/agua en QtQuick3D puro QML/JS

Investigación web (SearXNG + docs Qt + GPU Gems). Coordinador: guarda este informe; el researcher no pudo escribirlo.

## Recomendación ejecutiva

- Suma de **3 senos direccionales** como modelo principal.
- Gerstner opcional con `Q <= 0.55`.
- Malla inicial: **9 anillos × 32 segmentos**, ~300–320 vértices.
- Actualización CPU a 30 Hz, solo con el efecto visible.
- Reutilizar arrays; publicar `positions` y `normals` una vez por tick.
- Animar cáusticas con `Texture.positionU/V`, no regenerando `uv0s`.
- Atenuar amplitud cerca de paredes y limitar altura mediante clamp.
- Geometría para ondas grandes; textura para detalle fino.

GPU Gems: combinar ondulación geométrica de baja frecuencia con detalle de textura de mayor frecuencia:
<https://developer.nvidia.com/gpugems/gpugems/part-i-natural-effects/chapter-1-effective-water-simulation-physical-models>

## 1. Modelo de ola

Suma de senos: theta_i = k_i(D_i·p) - omega_i t + phi_i; h = h0 + sum A_i sin(theta_i).
k_i = 2π/L_i; omega_i = k_i S_i.

| Ola | Longitud rel. diámetro | Amplitud rel. | Dirección |
|---|---:|---:|---|
| 0 | 0.9–1.3 | 35–45 % | dominante |
| 1 | 0.55–0.85 | 25–35 % | +35–70° |
| 2 | 0.30–0.55 | 15–25 % | cruzada |
| 3 opcional | 0.18–0.30 | 5–12 % | cruzada |

Ondas con L < ~4× espaciamiento de vértices → textura, no geometría.

Gerstner: Px = x + sum Q_i A_i D_ix cos(theta); Pz análogo; Py = h0 + sum A_i sin(theta).
Q_i = Q/(k_i A_i N); condición segura sum Q_i k_i A_i <= 1; Q recomendado 0.25–0.55 (máx preset 0.7).
Atenuar desplazamiento lateral cerca de paredes. Seno por defecto; Gerstner para "crestas marcadas".

Normales analíticas: h_x = sum A_i k_i D_ix cos(theta); h_z análogo; n = normalize((-h_x,1,-h_z)).
Con iluminación se ve mejor que NoLighting; mantener planas si NoLighting o CPU crítico.

## 2. Densidad de malla

Centro + anillos concéntricos, segmentos alineados a la silueta, triángulos consistentes.

| Tamaño pantalla | Anillos × segs | Componentes |
|---|---:|---:|
| <250 px | 6 × 20 | 2–3 |
| 250–700 px | 8–9 × 24–32 | 3 |
| >700 px / rasante | 10–12 × 32–40 | 3–4 |

Δx <= L_min/4. LOD con histéresis ~15%; no cambiar nº vértices durante animación.
Qt: ProceduralMesh menos performante que Geometry C++:
<https://doc.qt.io/qt-6/qml-qtquick3d-helpers-proceduralmesh.html>

## 3. Animación de textura

Qt6 Texture: positionU/V, scaleU/V, rotationUV, pivotU/V, tiling (NO textureTransform genérico):
<https://doc.qt.io/qt-6/qml-qtquick3d-texture.html>
Dos capas tileables con scaleU/V distintos; por tick positionU/V += dt*vel (opuestos).
Preferible a regenerar uv0s (buffers estáticos). Sin CustomMaterial (shaders prohibidos).

## 4. Contención

usableHeight = surfaceY - bottomY; marginY = 5–10% usableHeight; ampTotal <= 0.35–0.45 usableHeight.
y = clamp(waveHeight, bottomY+marginY, surfaceY-marginY).
Paredes: w = smoothstep(0, marginWall, min(d)); h' = h0 + w(h-h0); marginWall 5–12% radio; Gerstner lateral ×w.
Peces: fishCeiling = surfaceY - fishMargin - ampBound; clamp tras Boids; sin colisión por vértice.

## 5. Optimización

indexes/UV/posiciones base una vez; reutilizar buffers; escribir por índice; asignar positions 1×/tick;
normals solo si el material las usa; no regenerar uv0s; Timer gateado (activo+visible+waterOn);
dt real clamp 0.10 s; precalcular D_i·p y k_i por vértice; LOD fuera del tick; medir en KWin real.
Objetivo: 200–500 vértices, 30 Hz, 3 componentes, textura animada.

## 6. Configuración propuesta

| Clave | Rango | Default |
|---|---:|---:|
| WaterWavesOn | bool | true |
| WaterWaveAmplitude | 0–30 % altura útil | 8 % |
| WaterWaveScale | 0.5–2.0 | 1.0 |
| WaterWaveSpeed | 0–2.0× | 0.65× |
| WaterWaveComponents | 1–4 | 3 |
| WaterWaveSharpness | 0–0.7 | 0.35 |
| WaterTextureSpeed | 0–2.0× | 0.8× |
| WaterMeshQuality | 0–2 | 1 |
| WaterUpdateHz | 15–60 | 30 |
| WaterWallMargin | 2–15 % radio | 8 % |
| WaterFishMargin | 2–15 % altura útil | 6 % |

Preset: amp 8%, 3 componentes, Q 0.35, vel 0.65×, malla 9×32, 30 Hz, dos cáusticas, gate intacto.