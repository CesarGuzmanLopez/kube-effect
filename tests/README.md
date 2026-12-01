# Pruebas de geometría pura

La suite importa directamente los módulos JS de package/, sin KWin ni escena
QtQuick3D. Ejecutar desde la raíz:

    /usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml

Incluye resolvers defensivos de constants.js, LOD y rectas de capas, losas,
arcos cilíndricos, tapas y el agua: geometría (rejilla polar + falda, bordes
N-gono/disco, fade de ola, normales con tilt, chorros de llave/desborde) y
física (muelle de chapoteo, llenado, agitación). No cubre funciones que
requieren effect, escena o capturas de KWin, ni los shaders GLSL de
CustomMaterial (qmltestrunner no ejecuta shaders).
