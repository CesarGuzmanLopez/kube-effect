# Pruebas de geometría pura

La suite importa directamente los módulos JS de package/, sin KWin ni escena
QtQuick3D. Ejecutar desde la raíz:

    /usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml

Incluye resolvers defensivos de constants.js, el parser de bordes y su
mapeo 0-based (edges.js), LOD y rectas de capas, losas, arcos cilíndricos
y tapas, y el parseo .glb / muestreo de clips de animación glTF
(gltfAnimation.js, con buffers sintéticos construidos en el propio test),
y los ejemplos incluidos (resolver ModelExample, tabla examplePath y
composición override/fallback, tst_examples.qml).
No cubre funciones que requieren effect, escena o capturas de KWin.
