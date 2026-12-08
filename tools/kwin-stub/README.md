# kwin-stub — typeinfo de org.kde.kwin para lint/LSP

KWin enlaza su API QML dentro del binario `kwin_wayland`
(`ecm_add_qml_module QT_NO_PLUGIN`): no hay qmldir ni qmltypes en disco y
qmllint/qmlls no resuelven `import org.kde.kwin`. Este stub los modela, con
SOLO los miembros que usa el efecto (lista: api.kde.org, "KWin Scripting QML
Types"; formato qmltyperegistrar, revision = major*256+minor).

- Material de análisis estático: nunca viaja en `package/` (lo cubre la
  regla store-only) y KWin lo ignora en runtime.
- `scripts/verify.sh` lo pasa con `-I tools/kwin-stub`; el editor lo inyecta
  igual (qmlls 6.12 desatiende `.qmlls.ini` si llega QML_IMPORT_PATH via -E).

Si el efecto usa tipos/miembros nuevos del API de KWin, amplía la lista aquí.
