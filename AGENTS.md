# AGENTS.md — kube-effect

Efecto de escritorio para KWin (cubo de escritorios, clon del cubo virgen de
KDE) en QML puro con QtQuick3D. Id `kube-effect`. Sin compilación y sin
módulo nativo: el artefacto es `package/` (KPackage type `KWin/Effect`) y
solo eso sube a la KDE Store. Solo Wayland. Docs en español; código y
comentarios en inglés; `config.ui` en inglés (fuente i18n) con traducciones
en `po/`. Un cambio por vez, verificado antes de pasar al siguiente.

## Reglas

- Solo QML/JS en `package/`. Nada de C++, CMake ni pasos de build: cubo,
  cilindro, tapas, capas de ventana, interior y suelo espejo se logran en
  runtime con QtQuick3D puro.
- **Solo Wayland**. Nada de X11/Xwayland ni rutas de compatibilidad.
- **Las pruebas visuales las hace el usuario** en su sesión (o en un
  `kwin_wayland --replace`/anidado que él arranque). El agente no saca
  capturas salvo que se pidan explícitamente.
- Antes de implementar, acordar el alcance; al terminar, `scripts/verify.sh`
  en verde y el gate Sonar OK.
- Comentarios en inglés, solo código vivo y contrato vigente en presente.
  Nada de narrar el pasado ("antes…", fechas de medidas, gates retirados) ni
  de referenciar código muerto; los bloques gigantes van en pocas líneas.
- Sin commit sin la verificación visual del usuario cuando cambie el render.

## Mapa del repo

### `package/` — el artefacto de la tienda

- `metadata.json` — `KPackageStructure=KWin/Effect`,
  `X-Plasma-API=declarativescript`,
  `X-KDE-ConfigModule=kcm_kwin4_genericscripted`, `X-KWin-Border-Activate`,
  `X-KWin-Config-TranslationDomain=kwin_effect_kube_effect`, `KPlugin.Version`
  (el `versionLabel` del KCM se contrasta contra él).
- `contents/config/main.xml` — esquema KConfigXT: 72 entries, 19 enums.
- `contents/ui/config.ui` — KCM genérico: 72 widgets `kcfg_*`, 154 celdas de
  formulario, `<connections>` señal→slot, sin lógica propia.
- `contents/locale/<lang>/LC_MESSAGES/*.mo` — catálogos compilados (6 idiomas).

### `contents/ui/` — 33 archivos .qml/.js (28 QML + 5 JS puro)

Escena y sólido:

- `main.qml` — SceneEffect raíz (KWin ScriptedEffect); monta la escena.
- `Cube.qml` — el sólido: N-gono/cilindro con huecos de ventana.
- `CubeFace.qml` — una cara + su pila de capas de ventana.
- `CapsPair.qml` — tapas superior e inferior.
- `ScreenView.qml` / `DesktopView.qml` — una vista por pantalla / por
  escritorio (una cara).
- `CubeCameraController.qml` — cámara.
- `SpinNode.qml` — giro lento propio (lo montan preset, imagen y modelo de
  archivo del interior).

Fondo del casco (`Hull*`):

- `HullBackground.qml` — capa base; elige color/gradiente/imagen/vídeo por
  `Background` y degrada vía Loader.
- `HullGradient.qml` — degradado lineal (rectángulo+gradiente).
- `HullRadial.qml` — degradado radial (único import de QtQuick.Shapes).
- `HullVideo.qml` — vídeo del casco (único import de QtMultimedia).

Interior y suelo:

- `Interior.qml` — objeto interior decorativo (una sola fuente activa:
  `InteriorSource`), anclas, offsets, marco, rotación.
- `InteriorModel.qml` — modelo .glb/.gltf/.obj del usuario (único import de
  QtQuick3D.AssetUtils); aislado en Loader para degradar sin el módulo.
- `InteriorTorus.qml` — preset toro (único import de QtQuick3D.Helpers).
- `Floor.qml` / `FloorMirror.qml` — tapete semitransparente y reflejo
  geométrico (copia volteada, sin pases post).

Capas de ventana (`Layer*`):

- `WindowLayers.qml` — capas 3D opt-in (cada ventana delante de su cara).
- `LayerQuad.qml`, `LayerDash.qml`, `LayerMarker.qml` — piezas de capa.
- `SlabMesh.qml` — losa (caja unitaria) compartida.

Mallas y otros:

- `Cap.qml`, `CapArrow.qml`, `CapMesh.qml` — tapa y marcador de
  orientación (flecha + cuadrante).
- `CylinderArcMesh.qml` — arco cilíndrico compartido por todas las caras.
- `VideoDome.qml` — vídeo 360 equirectangular (SkyBox).
- `DebugHud.qml` — HUD de depuración.

JS puro (sin imports de KWin ni escena):

- `constants.js` — enums y escalares; `DEFAULT_*` = defaults NO-enum del
  esquema. Contrato con `main.xml` (ver Contratos).
- `edges.js` — parser de bordes de pantalla: convención KCM 1..8 → enum
  0-based de KWin (`TopEdge=0`).
- `layerGeometry.js` — fórmulas de profundidad de capas, LOD del cubo, losa
  unitaria, clamps kwinrc de `WindowLayer*`.
- `arcGeometry.js` — generador de arcos cilíndricos (detrás de
  `CylinderArcMesh.qml`).
- `capGeometry.js` — generador de tapas (detrás de `CapMesh.qml`).

### Herramientas

- `scripts/verify.sh` — batería completa (ver Verificación). `--fix` aplica
  `qmlformat`.
- `scripts/check-schema.py` — contrato `main.xml ↔ config.ui ↔ constants.js`.
- `scripts/i18n.py` — `extract` regenera `po/messages.pot`; `build`
  compila `po/*.po` a `package/contents/locale/<lang>/LC_MESSAGES/*.mo`.
- `scripts/kwin-nested-test.sh` — KWin anidado para la prueba visual.
- `tools/kwin-stub/` — typeinfo de `org.kde.kwin` solo para lint/LSP.
- `tests/` — suite qmltestrunner (lógica pura).

## Contratos

`scripts/check-schema.py` valida que el KCM genérico no desincronice el
esquema con los widgets y `constants.js` (una elección reordenada o una
tabla desincronizada cambia en silencio lo que ve cada usuario):

- cada default Enum es uno de sus choices y los nombres de choice son únicos;
- `constants.js` refleja `main.xml`: mismos nombres de enum, mismo orden,
  índices 0..n-1;
- cada entry tiene exactamente un widget `kcfg_*` y viceversa;
- cada clase de widget casa con el tipo del entry (Url→`KUrlRequester`,
  Color→`KColorButton`, Int→`QSlider`/`QSpinBox`, Double→`QDoubleSpinBox`,
  Enum→`QComboBox`, Bool→`QCheckBox`, String→`QLineEdit`);
- dos items no comparten celda (row, column) en un QFormLayout (el segundo se
  descarta); se recorre recursivo (tabs, scrolls, group boxes);
- los combos Enum listan las choices en orden del esquema;
- los rangos (QSlider/spin) usan min/max del esquema cuando se declaran;
- los `<connections>` referencian widgets existentes (QUiLoader descarta en
  silencio una conexión a un typo);
- nombres de `<entry>` únicos en `main.xml`;
- `versionLabel` == `"kube-effect "` + `KPlugin.Version` de
  `metadata.json`;
- cada combo Enum que maneja un QStackedWidget tiene una página por choice.

Defaults NO-enum: `check-schema.py` contrasta los valores contra las
constantes `DEFAULT_*` de `constants.js` (alias cortos en
`DEFAULT_CONSTANT_ALIASES`). Requiere Python 3.11+.

`edges.js`: el KCM guarda la convención de usuario 1..8 (1=Top …
8=TopLeft) como string; `edges.js` la parsea y mapea al enum 0-based de KWin
(`TopEdge=0`). Índices 0-based en todos los mapeos de bordes.

## Verificación

`scripts/verify.sh` (exit 0 = verde) ejecuta 9 checks:

1. **qmllint** — cualquier `Error:` o exit≠0 falla. Warnings solo en las
   categorías admitidas
   `ALLOWED='unqualified import unused-imports id-shadows-member property-override unresolved-type'`.
   `missing-property`/`incompatible-type` NO se admiten: el ruido de
   runtime (delegates dinámicos, sólidos Node-typed, singletons de KWin,
   splat scalar→vector3d) se silencia con `qmllint disable` en el sitio o por
   fichero, así que un nuevo unknown-property falla la batería.
2. **qmlformat** — el árbol debe estar formateado (IndentWidth=2,
   `.qmlformat.ini`). `--fix` lo aplica.
3. **xmllint** `config.ui` y `main.xml`.
4. **metadata.json** JSON válido.
5. **check-schema.py** — el contrato de arriba.
6. **bash -n** `scripts/kwin-nested-test.sh`.
7. **store-only** — `package/` solo QML/JS/XML/UI/JSON, salvo
   `contents/locale/**/*.mo`; nada más.
8. **tests** — `qmltestrunner -input tests/ -import /usr/lib/qt6/qml`.
9. **i18n** — los 6 `.mo` presentes y `msgfmt --check` sobre cada
   `po/<lang>.po`.

Uso:

```sh
scripts/verify.sh            # batería completa
scripts/verify.sh --fix      # aplica qmlformat
```

Rutas de Qt sobrescribibles con `QT6_BIN` (default `/usr/lib/qt6/bin`) y
`QML_IMPORT` (default `/usr/lib/qt6/qml`).

## i18n

Fuente: inglés en `config.ui` + strings QML vía `i18nd`/`i18ndc`. Dominio
`kwin_effect_kube_effect`; 6 idiomas: `es fr zh_CN ja de pt_BR`.

```sh
python3 scripts/i18n.py extract   # regenera po/messages.pot (config.ui + i18nd)
python3 scripts/i18n.py build     # compila po/*.po → .mo (msgfmt --check)
```

Flujo: editar strings → `extract` → `msgmerge` sobre `po/*.po` → `build`
→ `verify.sh`. Los `.mo` se regeneran con `build`; no se editan a mano.
`verify.sh` exige los 6 `.mo` presentes y `msgfmt --check` en cada `.po`.

## Tests

6 archivos `tests/tst_*.qml`, 28 funciones `test_*`, 40 ejecuciones
(data-driven). Suite de lógica pura: importa los JS de `package/` sin KWin ni
escena QtQuick3D. Cubre resolvers defensivos de `constants.js`, parser de
bordes y mapeo 0-based (`edges.js`), LOD y rectas de capas/losas
(`layerGeometry.js`), arcos cilíndricos y tapas (`arcGeometry.js`,
`capGeometry.js`), cámara. No cubre funciones que requieren `effect`, escena
o capturas de KWin.

```sh
/usr/lib/qt6/bin/qmltestrunner -input tests/ -import /usr/lib/qt6/qml
```

## Arnés anidado

`scripts/kwin-nested-test.sh` abre un KWin anidado (ventana 1600x900) como
instalación limpia: kwinrc de fábrica, 3 escritorios virtuales, una app por
cara (`konsole dolphin kate`), plasmashell con panel y wallpaper direccional
generado en línea. Aislamiento total (bus D-Bus propio, XDG_CONFIG_HOME y
XDG_DATA_HOME temporales, socket Wayland propio, árbol `kube-effect-nested-$UID`
en `${TMPDIR:-/tmp}`). Meta+K no llega (el host se lo queda): el arnés
registra su propio atajo (por defecto `Meta+Shift+K`; `KUBE_NESTED_SHORTCUT`
lo cambia).

Flags: `--no-plasma`, `--no-apps`, `--all`, `--no-follow`,
`--no-test-wallpaper`, `--help`. Env útiles:
`KUBE_NESTED_CONFIG=clean|host`, `KUBE_NESTED_APPS`,
`KUBE_NESTED_LOG_RULES`, `KUBE_NESTED_INHERIT_EFFECT_SECTION=0`,
`KUBE_NESTED_WAYLAND_DEBUG=1`, `KUBE_NESTED_KEEP_EFFECTS`,
`KUBE_NESTED_WALLPAPER=test|system`. No toma capturas: las pruebas las hace
el usuario en esa ventana. `--no-follow` sale dejándolo vivo (se para con el
`kill` que imprime).

## Stub de lint

`tools/kwin-stub/` modela `org.kde.kwin` (qmldir + qmltypes) SOLO con los
miembros que usa el efecto: KWin enlaza ese módulo dentro de `kwin_wayland`
(`ecm_add_qml_module QT_NO_PLUGIN`), sin qmldir en disco, y qmllint/qmlls no
pueden resolver `import org.kde.kwin`. No viaja en `package/` (la regla
store-only lo cubre); `verify.sh` lo pasa con `-I tools/kwin-stub` y
`.qmlls.ini` lo declara en `importPaths`. Si añades tipos/miembros nuevos
del API de KWin, amplía aquí la lista (revision = major*256+minor).

## Sonar

Gate local en `http://localhost:9000` (instancia compartida),
`sonar-project.properties` con `sonar.sources=package,scripts` y
`sonar.text.inclusions` (QML/JS/JSON/XML/Sh se revisan como texto: secretos).

```sh
SONAR_TOKEN=$(<.sonar-token) sonar-scanner \
  -Dsonar.projectVersion=$(jq -r '.KPlugin.Version' package/metadata.json)
```

`.sonar-token` y `.sonar-admin-pass` están gitignored; nunca imprimas el
token.

## Pitfalls conocidos

- **KWin cachea el QML en memoria**: tras cambiar QML, reiniciar KWin o usar
  la sesión anidada (bug #514131).
- **Degradación QtQuick3D**: ProceduralMesh exige Qt 6.6+ (sin él, caras
  planas); TorusGeometry Qt 6.9+ (sin él, cubo built-in); RuntimeLoader para
  .glb/.gltf/.obj; APIs per-screen de KWin desde 6.7 con fallback a
  `Workspace.currentDesktop` para 6.0–6.6.
- **Categorías qmllint**: solo las de `ALLOWED`; el resto falla. Silenciar
  ruido de runtime con `qmllint disable` en el sitio, nunca añadiendo la
  categoría a `ALLOWED`.
- **`.mo`**: se regeneran con `i18n.py build`; no editarlas a mano.
- **Requisitos**: KWin/Plasma 6.0+ (6.6+ recomendado por bug 485927; 6.8+ en
  NVIDIA por bug 522424), módulo `qt6-quick3d`.
