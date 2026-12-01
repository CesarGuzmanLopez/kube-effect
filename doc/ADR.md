# Decisiones (ADR)

Única fuente de decisiones: la tabla de abajo. El detalle histórico se eliminó; solo importa la decisión final y las reglas vigentes.

| ADR | Decisión final |
| --- | --- |
| ADR-001 | Solo dos formas: polígono y cilindro |
| ADR-002 | Cilindro isométrico con ProceduralMesh, sin shader |
| ADR-003 | Sin piel: el sólido son sólo caras; el "casco" es el espacio tambien llamado skybox |
| ADR-004 | Fondo de cara = wallpaper REAL del escritorio |
| ADR-005 | Reglas por número de escritorios |
| ADR-006 | Casco configurable (todas las opciones) |
| ADR-007 | Interior = objetos decorativos 3D/2D |
| ADR-008 | Capas de ventana (z-index) hacia dentro, tope 150 px |
| ADR-009 | Recargar QML: reiniciar KWin o anidado |
| ADR-010 | Animar escalares, derivar vectores |
| ADR-011 | Distribución híbrida: QML baseline + Kube Effect Plus independiente |
| ADR-012 | El código nativo se compila bajo demanda; nunca automático |
| ADR-013 | Degradado: radial real sin cónico; el usuario define la proporción de la imagen |
| ADR-014 | Pestaña Advanced: solo tres claves avanzadas |
| ADR-015 | Arnés anidado: compila siempre antes, aborta si falla |
| ADR-016 | `features.json`: catálogo de features y dependencias |
| ADR-017 | Degradado giratorio: tres orientaciones y el radial mueve el foco |
| ADR-018 | «Kube Effect Plus»: nombre, fuentes en el paquete y Advanced en lenguaje llano |
| ADR-019 | El vídeo es una imagen con otra fuente; dependencia opcional declarada |
| ADR-020 | El vídeo 360 se pinta en una cúpula, no en el SkyBox |
| ADR-021 | Transparencia de caras antes del cilindro |
| ADR-022 | Lote de estabilidad pre-cilindro |
| ADR-023 | Sin LOD de caras; modo DebugOverlay permanente |
| ADR-024 | Hoja 2D: la forma vive en Cube, no en otra vista |
| ADR-025 | Cilindro segmentado con hueco lineal |
| ADR-026 | Overlap del cilindro: centroide por cara + alphaMode explícito |
| ADR-027 | Tapas: dos superficies de cierre inscritas en el sólido |
| ADR-028 | Capas de ventana: modelo H (huecos en la cara intacta) |
| ADR-029 | El modelo interior lo trae el usuario: glTF local, cargado en runtime |
| ADR-030 | Interior MVP: un solo objeto elegido por el selector exclusivo InteriorSource (archivo/imagen/forma; la prioridad implícita se retiró con el KCM de tres selectores), presets procedurales con anclas/offsets/frame Solid-View, luz orientable y spin en toda fuente |
| ADR-031 | Suelo semitransparente con espejo REAL: copia geométrica de las caras (FloorMirror) volteada sobre el plano, reusa la Texture de captura; SSR retirado (falla con un objeto que llena la pantalla) |

## Reglas vigentes

- **QML puro** en `package/`; `native/` es opcional (Kube Effect Plus) y nunca se compila automáticamente.
- **Solo Wayland**: el arnés anidado no levanta Xwayland.
- **Cubo virgen por defecto**: `WindowLayering=false` es paridad píxel; las features son opt-in.
- **Capas de ventana (ADR-028)**: modelo H — la cara conserva su grab con huecos exactos (`wId=""`) y cada ventana flota delante en +z por `stackingOrder` (ladder incondicional, tope 150 px, `WindowLayerGap` default 30). En reposo `Mask` y profundidad escrita; al girar `Blend` con `WindowLayerRotationOpacity` (0.7; 1.0 mantiene el orden). Velo de huecos opt-in (0). Grosor opt-in (0), caja cerrada con frente/dorso de una sola captura y cantos iluminados solo con el flag. El rect visible se deriva por fórmula (nunca grabToImage en runtime); el margen de sombra se compensa con `WindowLayerRimMode` (px o %), recorte y caja siempre juntos. `WindowLayerMarker` (off) es el punto + X de diagnóstico.
- **Interior (ADR-029/ADR-030)**: un solo objeto con prioridad `ModelFile` > `InteriorImage` > `InteriorObject` (presets procedurales QtQuick3D, sin assets); 1+ escritorios (`InteriorSide` Auto: centrado en el volumen —visible por huecos y al girar, decisión del usuario tras ver que el flotado sale de la silueta—, hoja 1-2 detrás con gap de `sheetGap`, `Front` opt-in); anclas X/Y + offsets %/px + frame `Solid`/`View`; el glTF local se carga en runtime con `RuntimeLoader` aislado, sin compilar ni convertir.
- **Antes de implementar**: actualizar `doc/requerimientos.md`. Todo lo comprueba `make lint`; limpio antes de commit.
