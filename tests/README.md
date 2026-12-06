# Pruebas de lógica pura

La suite importa directamente los módulos JS de package/, sin KWin ni escena
QtQuick3D. 18 ficheros `tst_*.qml`, 199 funciones `test_*` (176 casos +
23 proveedores `test_*_data`), 332 ejecuciones (data-driven). Ejecutar
desde la raíz:

    /usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml

Cubre:

- resolvers defensivos de constants.js (incluidos los de cap —contenido,
  gradiente, fit, opacidad y fuente local—, que alimentan ambos lados),
  defaults de instalación y filtro local de la fuente de fondo
  (tst_constants.qml, tst_defaults.qml);
- parser de bordes y mapeo 0-based (tst_edges.qml);
- LOD y rectas de capas (tst_layerGeometry.qml);
- arcos cilíndricos y tapas (tst_arc_capGeometry.qml);
- parseo .glb, muestreo de clips con buffers sintéticos y resolución de clip
  por nombre (tst_gltfAnimation.qml);
- contain-fit del modelo de archivo (tst_interiorGeometry.qml);
- cámara y ejemplos incluidos (tst_cubeCameraController.qml,
  tst_examples.qml);
- giro lento y fase del espejo (tst_spinNode.qml);
- acuario Atlantis: resolvers y gate de volumen (tst_atlantis_resolvers.qml),
  Boids con rejilla de vecinos, contención por semiplanos/radio y variedad
  determinista (tst_atlantis_swim.qml), huella del sólido —esquinas,
  muestreo uniforme en área y predicados de contención
  (tst_atlantis_geometry.qml), horario de clips, descanso y ataque
  (tst_atlantis_behavior.qml), flora estática (tst_atlantis_flora.qml) y
  disturbio por giro, `surge` y descanso endurecido
  (tst_atlantis_disturbance.qml).

No cubre funciones que requieren effect, escena o capturas de KWin.
