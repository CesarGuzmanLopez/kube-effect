# TODO — kube-effect

Pendiente real, sin historia. Cada item se implementa **después** de actualizar
doc/requerimientos.md y se cierra con `make lint` en verde + prueba visual del
usuario en el anidado. Estado de features: package/contents/config/features.json.

## Features pendientes

1. **Interior del cubo + presets** (`interior`, ADR-029 + ADR-030 — única feature `planned`).
   Implementado: un objeto con prioridad `ModelFile` > `InteriorImage` >
   `InteriorObject` (primitivas procedurales), anclas X/Y + offsets %/px, frame
   `Solid`/`View`/`Fixed`, lado `InteriorSide` Auto (centrado en el volumen, visible por huecos; detrás en la hoja; Front opt-in), spin, color y luz orientable.
2. **Suelo con reflejo** (`floor`, ADR-031 enmendado). Espejo REAL por
   geometría (`FloorMirror.qml`: copia de las caras volteada sobre el plano,
   reusa la Texture de captura de cada cara) + tapete semitransparente
   (`Floor.qml`). Claves: `Floor`, `FloorDistance` (120), `FloorSize` (150),
   `FloorColor`, `FloorIOR` (fuerza de la imagen), `FloorOpacity`
   (transparencia). SSR retirado (fallaba con ángulos con un objeto que
   llena la pantalla). UI en tab Reflejo. Falta prueba visual en el anidado
   (default off = paridad). Pasar a `stable` al verificar.
   Falta: prueba visual del usuario en el anidado (1/2/3+ escritorios, polígono y
   tambor, las tres fuentes) y pasar a `stable` en el catálogo.

## Refactor por módulos (2026-11-29, doc/requerimientos.md §8) — HECHO, falta prueba visual

- [x] Separación por módulos + minificado de ScreenView.qml (927→347),
      constants.js (917→613), WindowLayers.qml (851→315), Cube.qml (624→542)
      y config.ui (1710→1598), sin cambio de comportamiento (gates en verde:
      check-schema, check-ui, check-layers + selftest, check-features).
      Módulos nuevos: HullBackground.qml, DebugHud.qml, VideoDome.qml,
      LayerQuad.qml, LayerMarker.qml, LayerDash.qml, CapsPair.qml; estados de
      cámara movidos a CubeCameraController.qml.
- [x] Auditoría por parejas (10 parejas + 6 archivos sueltos): comentarios
      comprimidos a contrato vigente, muertos fuera (ids mark/dash, arg
      `false` de mouseMoved, backgroundImageSet de HullBackground), dups
      consolidados (sideUv, rotateBy, quadRef, cropped/placedRect,
      resetVideoState, videoItem guarda única, tapas en Repeater3D).
      Gates en verde tras cada pareja; Sonar GATE OK.
- [ ] **Prueba visual del usuario en el anidado** (render debe ser idéntico;
      `./scripts/kwin-nested-test.sh --no-follow`). Sin commit hasta entonces.
      Ojo: tapas ahora via Repeater3D (model 2) — confirmar superior/inferior
      y el espejo u→1−u con Arrow.

## Módulos nativos investigados (2026-11-29, web + doc oficial Qt 6.8/6.12)

Adoptables si se piden (nativos, sin C++ ni build, verificados en doc.qt.io):

- `QtQuick3D.Helpers` → `ExtendedSceneEnvironment` (desde Qt 6.5):
  reemplaza SceneEnvironment y expone bloom/glow/DOF/vignette/FXAA/dithering
  como propiedades. Va detrás de Loader (regla de aislamiento de Helpers).
  Solo si el usuario quiere FX; no es una optimización. FXAA suaviza bordes
  del cubo a cambio de un pase extra.
- `QtQuick.Effects` → `MultiEffect`: sucesor oficial de GraphicalEffects,
  un solo shader con blur/sombra/brillo/contraste/saturación; shaders embebidos
  en el módulo (sin .qsb propio). Para pulido 2D (p. ej. viñeta del casco);
  cada uso cuesta un pase GPU — no reemplaza el velo actual (Rectangle barato).
- `QtQuick3D.AssetUtils` → `RuntimeLoader`: ya planificado para el interior
  (ADR-029).

Callejones verificados (no adoptar):

- `Texture.generateMipmaps` + `mipFilter`: la doc lo dice explícito — se
  IGNORA para texturas de `sourceItem` (WindowThumbnail): "Mipmap generation
  for dynamic textures is not feasible... the value of this property is
  ignored". Solo serviría para texturas de archivo (CapImage, lightProbe).
- View caching de `QuickSceneEffect` (KWin): existe (`setViewCachingEnabled`)
  pero es C++-only en 6.8.3 — no hay Q_PROPERTY en el binario, un efecto QML
  no puede activarlo; el panorama se re-decodifica por activación.
- `qmlcachegen`/`.qmlc` en KPackage: kpackagetool6 copia QML tal cual; KWin
  no compila el QML de efectos. Nada que empaquetar.
- `Instancing`/`InstanceList`: un quad por ventana necesita una TEXTURA
  única por instancia; el instancing comparte material. Repeater3D es lo
  correcto.
- `QtQuick3D.Effects` (HDRBloomTonemap etc.): flujo de EffectManager/Design
  Studio; `ExtendedSceneEnvironment` lo cubre mejor y sin módulo extra.
- `org.kde.kwin`: en 6.8 el set QML público ya está todo usado (SceneView,
  Workspace, Window/FilterModel, WindowThumbnail, VirtualDesktopModel,
  ScreenEdgeHandler, ShortcutHandler). WindowHeap (private/effects) es API
  interna, no para terceros. Más Kirigami en un efecto = peso sin ganancia.
