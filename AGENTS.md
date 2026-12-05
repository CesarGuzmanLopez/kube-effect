# AGENTS.md — kube-effect

Cubo de escritorios para KWin en **QML puro**, clon del cubo virgen de KDE.
Id `kube-effect`. Sin compilación y sin módulo nativo: el artefacto es
`package/` — eso y solo eso sube a la KDE Store; el repo mantiene tres
herramientas (`scripts/verify.sh` + `scripts/check-schema.py` +
`scripts/i18n.py`), el arnés de prueba (`scripts/kwin-nested-test.sh`) y
los tests (`tests/`, qmltestrunner). Docs en español; código y comentarios
en inglés; `config.ui` en inglés (fuente i18n) con traducciones en `po/`.
Un cambio por vez, verificado antes de pasar al siguiente.

## Reglas

- Solo QML/JS en `package/`. Nada de C++, CMake ni pasos de build: el cubo,
  el cilindro, las tapas, las capas de ventana, el interior y el suelo
  espejo se lograron todos en runtime con QtQuick3D puro.
- **Solo Wayland**. Nada de X11/Xwayland ni rutas de compatibilidad.
- **Las pruebas las hace el usuario** en su sesión (o en un
  `kwin_wayland --replace`/anidado que él arranque). El agente no saca
  capturas salvo que se pidan explícitamente.
- Antes de implementar, acordar el alcance; al terminar,
  `scripts/verify.sh` en verde y el gate Sonar OK.
- Comentarios: solo código vivo y contrato vigente en presente. Nada de
  narrar el pasado ("antes…", fechas de medidas, gates retirados) ni de
  referenciar código muerto; los bloques gigantes van en pocas líneas.
- Sin commit sin la verificación visual del usuario cuando cambie el render.

## Dónde está cada cosa

- `package/` — el artefacto de la tienda: `contents/ui/` (QML + JS puro),
  `contents/config/` (`main.xml` + `config.ui` del KCM genérico
  `kcm_kwin4_genericscripted`: widgets `kcfg_*` y `<connections>` señal→slot,
  sin lógica propia) y `metadata.json`.
- `scripts/verify.sh` — la batería de verificación (qmllint, qmlformat,
  xmllint, JSON, contrato KCM, gate de catálogos i18n, sintaxis del arnés,
  paquete store-only que admite `contents/locale/*.mo`).
- `scripts/check-schema.py` — el contrato `main.xml ↔ config.ui ↔
  constants.js` (defaults, orden de enums, un widget por entry, tipos
  KConfigXT, celdas sin solape; defaults NO-enum contra `DEFAULT_*`).
- `scripts/i18n.py` — `extract` regenera `po/messages.pot` desde
  `config.ui` + `i18nd` de QML; `build` compila los `po/*.po` a
  `package/contents/locale/<lang>/LC_MESSAGES/*.mo` (msgfmt). Los `.mo`
  se regeneran con `build`; no se editan a mano.
- `tools/kwin-stub/` — typeinfo de `org.kde.kwin` solo para lint/LSP (el
  upstream enlaza ese módulo dentro de `kwin_wayland`, sin qmldir en disco).
  No se instala ni viaja en `package/`: `verify.sh` lo pasa con `-I` y
  `.qmlls.ini` lo declara en `importPaths`.
- `scripts/kwin-nested-test.sh` — anidado KWin para la prueba visual del
  usuario (bus/config/data aislados, wallpaper direccional generado en
  línea, una app por escritorio).
- `tests/` — 33 tests `qmltestrunner` (parser y mapeo 0-based de bordes,
  resolvers de enums).
- `README.md` + `LICENSES/` — página y licencias SPDX.

## Verificación

```sh
scripts/verify.sh            # batería completa (exit 0 = verde)
scripts/verify.sh --fix      # aplica qmlformat cuando toca sangrías
./scripts/kwin-nested-test.sh --no-follow   # anidado para la prueba visual
```

El gate local de calidad es el Sonar de `localhost:9000`
(`sonar-project.properties`; la versión se inyecta con
`-Dsonar.projectVersion` desde `package/metadata.json`).

Tras cambiar QML: reiniciar KWin o usar la sesión anidada (KWin cachea el
QML en memoria, bug #514131).
