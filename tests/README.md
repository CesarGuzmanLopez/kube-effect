# Pruebas de geometría pura

La suite importa directamente los módulos JS de package/, sin KWin ni escena
QtQuick3D. Ejecutar desde la raíz:

    /usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml

Incluye resolvers defensivos de constants.js, el parser de bordes y su
mapeo 0-based (edges.js), LOD y rectas de capas, losas, arcos cilíndricos
y tapas. No cubre funciones que requieren effect, escena o
capturas de KWin.
