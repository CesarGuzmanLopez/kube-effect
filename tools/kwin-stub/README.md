# kwin-stub — typeinfo de org.kde.kwin para lint/LSP

KWin declara su API QML con `ecm_add_qml_module(kwin URI "org.kde.kwin"
QT_NO_PLUGIN)`: los tipos (`SceneEffect`, `VirtualDesktopModel`,
`WindowModel`, `WindowFilterModel`, `WindowThumbnail`, `Workspace`,
`ScreenEdgeHandler`, `ShortcutHandler`, …) van enlazados dentro del
binario `kwin_wayland` y **no existe qmldir ni qmltypes en disco** para el
módulo raíz. Por eso qmllint/qmlls, fuera de KWin, no pueden resolver
`import org.kde.kwin` ("Failed to import org.kde.kwin", "X was not
found" [import]) — el ruido que este stub elimina.

- `org/kde/kwin/qmldir` + `kwin-lint-stub.qmltypes` modelan SOLO los
  miembros usados por el efecto (lista: api.kde.org,
  "KWin Scripting QML Types", Qt 6.12).
- Es material de analisis estatico: NUNCA viaja en `package/` (la regla
  store-only se mantiene; `verify.sh` lo comprueba) y KWin en runtime
  ignora este directorio — los tipos reales salen del binario.
- `scripts/verify.sh` lo pasa con `-I tools/kwin-stub`.
- El editor (nvim) lo inyecta `configs/lspconfig.lua` con `-I` cuando el
  proyecto lo contiene; `.qmlls.ini` no basta (qmlls 6.12 lo desatiende
  si llega QML_IMPORT_PATH via -E).

Si anades tipos/miembros nuevos del API de KWin al efecto, ampliad aqui
la lista (formato qmltyperegistrar: revision = major*256+minor).
