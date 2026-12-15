# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Steps 8, 9b, 9c and 10 of scripts/verify.sh.

verify_check_tests() {
  # 8. lógica pura: suite qmltestrunner (tests/, fuera del paquete)
  tlog=$(mktemp "${TMPDIR:-/tmp}/kube-tests.XXXXXX")
  # offscreen: qmltestrunner needs a platform plugin and a CI container has no
  # display (aborts without this).
  if QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}" "$QMLTESTRUNNER" -input tests/ -import "$QML_IMPORT" >"$tlog" 2>&1; then
    note "tests: $(grep -oE '[0-9]+ passed' "$tlog" | tail -1)"
  else
    bad "tests: qmltestrunner"
    tail -20 "$tlog"
  fi
  rm -f "$tlog"
}

verify_check_modelbytes() {
  # 9b. modelBytes.js: se GENERA de los .glb incluidos (solo canales de
  # animación). Si el árbol cambia un modelo, este fichero queda viejo y los
  # peces cargarían clips ausentes: se regenera y se compara.
  modelbytes_hash() {
    {
      sha256sum package/contents/ui/modelBytes.js
      find package/contents/ui/modelBytes -type f -name '*.js' -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum
    } | sha256sum | cut -d" " -f1
  }
  before=$(modelbytes_hash)
  if python3 scripts/gen-model-bytes.py >/dev/null 2>&1; then
    after=$(modelbytes_hash)
    if [ "$before" != "$after" ]; then
      bad "modelBytes estaba desactualizado y se regeneró: commitéalo"
    else
      note "modelBytes: al día (fachada + $(find package/contents/ui/modelBytes -type f -name '*.js' 2>/dev/null | wc -l) chunks)"
    fi
  else
    bad "modelBytes.js: scripts/gen-model-bytes.py falló"
  fi
}

verify_check_assimp() {
  # 9c. assimp: qt6-quick3d lo lista como dependencia OPCIONAL y sin él Qt
  # rechaza TODO .glb (RuntimeLoader -> Unsupported). El efecto carga igual, solo
  # se queda sin modelos, así que el aviso no falla la batería. La detección usa
  # ldconfig (nombre de la LIBRERÍA): Arch la llama assimp, Debian/openSUSE
  # libassimp5.
  if ! ldconfig -p 2>/dev/null | grep -q 'libassimp'; then
    if command -v pacman >/dev/null 2>&1; then
      assimp_hint="sudo pacman -S assimp"
    elif command -v dnf >/dev/null 2>&1; then
      assimp_hint="sudo dnf install assimp"
    elif command -v apt >/dev/null 2>&1; then
      assimp_hint="sudo apt install libassimp5"
    elif command -v zypper >/dev/null 2>&1; then
      assimp_hint="sudo zypper install libassimp5"
    else
      assimp_hint="instala la librería assimp de tu distribución"
    fi
    note "aviso: falta assimp (dependencia opcional de qt6-quick3d): los .glb no cargarán. $assimp_hint"
  fi
}

verify_check_reuse() {
  # 10. REUSE: cada fichero del repo lleva copyright y licencia SPDX (los assets
  # binarios y los documentos sin cabecera se anotan en REUSE.toml). reuse lint
  # falla si falta una anotación o si un texto de licencia queda sin usar.
  if command -v reuse >/dev/null 2>&1; then
    reuse_cmd=(reuse)
  elif command -v uvx >/dev/null 2>&1; then
    reuse_cmd=(uvx --quiet reuse)
  else
    reuse_cmd=()
  fi
  if [ "${#reuse_cmd[@]}" -eq 0 ]; then
    bad "reuse: no instalado (Arch: pacman -S reuse · Fedora: dnf install reuse · Debian/Ubuntu: apt install reuse · openSUSE: zypper install reuse · o uvx reuse)"
  elif reuse_out=$("${reuse_cmd[@]}" lint 2>&1); then
    note "reuse: $(printf '%s\n' "$reuse_out" | grep -oE '[0-9]+ / [0-9]+' | head -1) ficheros con copyright y licencia"
  else
    bad "reuse lint"
    printf '%s\n' "$reuse_out" | tail -40
  fi
}
