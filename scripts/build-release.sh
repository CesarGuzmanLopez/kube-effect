#!/usr/bin/env bash
# Genera el artefacto de publicación de la KDE Store:
#   dist/kube-effect-<version>.tar.gz  -> subible a store.kde.org
#
# Convención (la misma que opencode-quota-kde): el tarball lleva UNA carpeta de
# primer nivel con el Id del paquete (el de metadata.json) y dentro metadata.json
# + contents/. Así el "Install from file" del KCM de KWin y kpackagetool6 lo
# reconocen sin renombrar nada.
#
#   kpackagetool6 --type KWin/Effect --install dist/kube-effect-<version>.tar.gz
#
# El paquete NO se compila: es QML/JS + assets. Este script solo empaqueta y
# verifica. Ejecuta antes scripts/verify.sh.
#
# Reproducible: entradas ordenadas, dueño 0, mtime fijado y gzip sin nombre ni
# fecha, así el mismo árbol produce siempre el mismo sha256 (y el -9 aprieta el
# artefacto sin tocar los bytes del contenido).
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
# El Id viaja en rutas (rm -rf/tar): solo [A-Za-z0-9._-] o podría escapar de dist/.
case "$PKG_ID" in
*[!A-Za-z0-9._-]* | "")
  echo "error: KPlugin.Id inválido: $PKG_ID" >&2
  exit 1
  ;;
esac

# El base64 de los .glb se genera AQUÍ: lo que se publica siempre lleva los
# clips al día aunque el árbol venga de un checkout viejo.
python3 scripts/gen-model-bytes.py

OUT="dist"
TAR="$OUT/${PKG_ID}-${VERSION}.tar.gz"
STAGE="$OUT/$PKG_ID"
rm -f "$TAR"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp "$META" "$STAGE/"
cp -a "$PKG_DIR/contents" "$STAGE/contents"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime='2020-01-01' \
  -C "$OUT" -cf - "$PKG_ID" | gzip -9 -n >"$TAR"
rm -rf "$STAGE"

COUNT="$(tar tzf "$TAR" | wc -l)"
SIZE="$(du -h "$TAR" | cut -f1)"
BYTES="$(stat -c %s "$TAR")"
SHA="$(sha256sum "$TAR" | cut -d" " -f1)"
echo "$TAR  ($PKG_ID $VERSION, $COUNT entradas, $SIZE / $BYTES bytes)"
echo "sha256: $SHA"
