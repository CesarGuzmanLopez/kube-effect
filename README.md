# Kube Effect

Cubo de escritorios para KWin (clon del cubo virgen de KDE) en **QML puro**:
nada que compilar, todo en runtime con QtQuick3D. Solo Wayland.

## Requisitos

- **Plasma / KWin 6.0+ en Wayland** con el módulo QML `QtQuick3D`
  instalado (`qt6-quick3d` en Arch; el cubo oficial de KDE vive en
  `kdeplasma-addons` y usa el mismo módulo). Sin él, el efecto no carga:
  *«module QtQuick3D is not installed»*.
- **Recomendado KWin 6.6+**: en versiones anteriores las animaciones QtQuick
  están limitadas a 60 Hz (bug 485927). En NVIDIA, **KWin 6.8+**: stutter al
  crear contextos QtQuick (bug 522424). El MR kwin!4537 corrige la
  programación de repaints de QtQuick3D.

El efecto degrada con elegancia según la versión de Qt:

| Pieza | Módulo | Requiere | Sin él |
|---|---|---|---|
| Casco, cilindro, tapas | ProceduralMesh | Qt 6.6+ | caras planas |
| Preset toro | TorusGeometry | Qt 6.9+ | cubo built-in |
| Modelos .glb/.gltf/.obj | RuntimeLoader (QtQuick3D.AssetUtils) | — | — |

Las APIs per-screen de KWin (`currentDesktopForScreen`,
`setCurrentDesktopForScreen` y `SceneView.currentDesktop`) existen desde
KWin 6.7; el efecto usa fallback imperativo a `Workspace.currentDesktop`
para 6.0–6.6.

## Qué hace

- Escribe los escritorios virtuales en un cubo: polígono N-gono o cilindro
  isométrico; con 1-2 escritorios usa la hoja plana o el tambor de tres
  posiciones.
- Casco configurable: color, degradado (lineal/radial, fijo o girando con el
  centro), imagen 360 equirectangular (SkyBox) o vídeo de fondo.
- Tapas superior e inferior con marcador de orientación (flecha + cuadrante).
- Capas de ventana 3D opt-in: cada ventana flota delante de su cara según su
  orden de apilado, con hueco exacto en el grab, grosor (losa con canto
  iluminado) y presupuesto de coste por caras (LOD).
- Interior decorativo: un solo objeto — tu modelo 3D (.glb/.gltf/.obj local),
  una imagen 2D (PNG con alpha) o formas de fábrica procedurales — con
  anclas, offsets con signo (porcentaje o píxeles), marco
  Sólido/Vista/Quieto, rotación propia y luz orientable.
- Suelo espejo configurable: tapete semitransparente bajo el cubo con reflejo
  geométrico real (copia volteada, exacta a cualquier ángulo, sin pases post).
  El casco se refleja siempre; las ventanas-capa y el objeto interior son
  opcionales (pestaña Reflejo). Las ventanas comparten las texturas ya
  capturadas (cero capturas extra); el interior carga una segunda copia de su
  fuente mientras el suelo se ve.

## Usar

- Atajo: **Meta+K** (se cambia en Preferencias del sistema → Atajos de
  teclado → KWin → «Toggle Kube Effect»).
- Activación por bordes de pantalla (configurable; el KCM numera los
  bordes 1..8 — 1=Arriba … 8=ArribaIzq — y `edges.js` los mapea al enum
  0-based de KWin, `TopEdge=0`).
- Ajustes: engranaje del efecto en Preferencias del sistema → Gestión de
  ventanas → Efectos de escritorio → Kube Effect (pestañas Shape,
  Background, Appearance, Windows, Interior, Reflejo, Input, Advanced).

## Instalar

Desde la tienda: Preferencias del sistema → Gestión de ventanas → Efectos de
escritorio → «Obtener nuevos efectos…» → **Kube Effect**.

Manual (desarrollo o prueba):

```sh
kpackagetool6 --type KWin/Effect --upgrade package/    # o --install
./scripts/kwin-nested-test.sh                          # sesión anidada de prueba
```

Cambiar el QML exige reiniciar KWin (el compositor cachea los scripts, bug
#514131).

## Traducciones

- Idioma fuente: **inglés** (`config.ui` y strings QML). Traducciones:
  `es`, `fr`, `zh_CN`, `ja`, `de`, `pt_BR` en `po/*.po`
  (dominio `kwin_effect_kube_effect`, 192 msgids).
- El KCM genérico `kcm_kwin4_genericscripted` lee
  `X-KWin-Config-TranslationDomain` del `metadata.json` y carga
  `package/contents/locale/<lang>/LC_MESSAGES/*.mo`; se muestra en el
  idioma de la sesión.
- Herramienta: `scripts/i18n.py` — `extract` regenera
  `po/messages.pot` desde `config.ui` + `i18nd` de QML; `build`
  compila los `.po` a `.mo` dentro de `package/contents/locale/`
  (msgfmt).

```sh
# editar strings → extract → actualizar po (msgmerge) → build → verify
scripts/i18n.py extract
scripts/i18n.py build
```

- Limitación conocida: el runtime QML de KWin no registra
  `contents/locale`; el texto del atajo («Toggle Kube Effect») solo se
  traduce si el `.mo` está en `~/.local/share/locale/<lang>/LC_MESSAGES/`.
  El KCM sí se traduce siempre.
- Los `.mo` viajan dentro del paquete (artefacto store); `verify.sh`
  valida los catálogos (gate i18n).

## Desarrollo

El repo es el paquete `package/` más las herramientas:
`scripts/verify.sh` (batería: qmllint/qmlformat/xmllint/JSON/contrato KCM,
gate de catálogos i18n, paquete store-only que admite
`contents/locale/*.mo`), `scripts/check-schema.py` (contrato
`main.xml ↔ config.ui ↔ constants.js`, incluidos los defaults NO-enum
contra `DEFAULT_*`), `scripts/i18n.py` (extract/build de catálogos) y
`scripts/kwin-nested-test.sh` (anidado para la prueba visual). Tests:
`tests/` con 33 tests `qmltestrunner` (parser y mapeo 0-based de bordes,
resolvers de enums). Nada se compila: todo el efecto es QML/JS en runtime.

## Diagnóstico

```sh
QT_QPA_PLATFORM=offscreen scripts/verify.sh   # batería completa sin sesión gráfica
kpackagetool6 --type KWin/Effect --upgrade package/
journalctl --user -b | grep -Ei 'qml|quick3d|kwin|rhi'
```

Si el efecto no carga: comprobar que `qt6-quick3d` está instalado y
reiniciar KWin (caché QML).

## Licencia

GPL-2.0-or-later (SPDX en `LICENSES/`; los ficheros aceptan también
GPL-3.0-only y LicenseRef-KDE-Accepted-GPL). El código QML parte del efecto
cube oficial de KDE (Vlad Zahorodnii y contribuidores).
