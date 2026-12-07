#!/usr/bin/env bash
# Genera el artefacto de publicación de la KDE Store:
#   dist/kube-effect-store.tar.gz   -> subible a store.kde.org
#
# Convención (la misma que opencode-quota-kde): el tarball lleva UNA carpeta de
# primer nivel con el Id del paquete (el de metadata.json) y dentro metadata.json
# + contents/. Así el "Install from file" del KCM de KWin y kpackagetool6 lo
# reconocen sin renombrar nada.
#
#   kpackagetool6 --type KWin/Effect --install dist/kube-effect-store.tar.gz
#
# El paquete NO se compila: es QML/JS + assets. Este script solo empaqueta y
# verifica. Ejecuta antes scripts/verify.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

PKG_DIR="package"
META="$PKG_DIR/metadata.json"
[ -f "$META" ] || {
  echo "error: falta $META" >&2
  exit 1
}

PKG_ID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$META")"
VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$META")"
[ -n "$PKG_ID" ] || {
  echo "error: KPlugin.Id vacío" >&2
  exit 1
}

OUT="dist"
TAR="$OUT/${PKG_ID}-store.tar.gz"
rm -f "$TAR"
rm -rf "$OUT/$PKG_ID" "$OUT/build"
mkdir -p "$OUT/$PKG_ID"
cp "$META" "$OUT/$PKG_ID/"
cp -a "$PKG_DIR/contents" "$OUT/$PKG_ID/contents"
tar czf "$TAR" -C "$OUT" "$PKG_ID"
rm -rf "$OUT/$PKG_ID"

COUNT="$(tar tzf "$TAR" | wc -l)"
SIZE="$(du -h "$TAR" | cut -f1)"
SHA="$(sha256sum "$TAR" | cut -d" " -f1)"
echo "$TAR  ($PKG_ID $VERSION, $COUNT entradas, $SIZE)"
echo "sha256: $SHA"
