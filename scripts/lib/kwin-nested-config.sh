# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Nested kwinrc, shortcut and test-wallpaper setup for kwin-nested-test.sh.

nested_configure_kwinrc() {
  # 3. Config del anidado. KUBE_NESTED_CONFIG=clean (defecto) = FÁBRICA: no se
  #    copia tu kwinrc, así que el anidado corre sin tus efectos, atajos ni ajustes
  #    personales, y [Effect-kube-effect] tampoco se hereda salvo
  #    KUBE_NESTED_INHERIT_EFFECT_SECTION=1. KUBE_NESTED_CONFIG=host copia el
  #    kwinrc completo del host y apaga los demás efectos.
  nested_harness_rm_rf "$CFG/kwinrc" "$CFG/kwinrc.tmp"
  CONFIG_MODE="${KUBE_NESTED_CONFIG:-clean}"

  case "$CONFIG_MODE" in
  clean)
    SAY "config de fábrica (KUBE_NESTED_CONFIG=clean)"
    ;;
  host)
    SAY "config heredada del host (KUBE_NESTED_CONFIG=host)"
    [ -f "$HOST_KWINRC" ] && cp "$HOST_KWINRC" "$CFG/kwinrc"
    ;;
  *)
    echo "error: KUBE_NESTED_CONFIG vale '$CONFIG_MODE' (limpia|host)" >&2
    exit 2
    ;;
  esac

  # 3 escritorios por defecto = 3 caras: el mínimo que el acuario Atlantis
  # necesita (el gate exige >= 3). KUBE_NESTED_DESKTOPS lo cambia; con 1-2 el
  # cubo queda como hoja y el acuario no pinta nada (paridad virgen).
  kwriteconfig6 --file "$CFG/kwinrc" --group Desktops --key Number "$DESKTOPS"
  kwriteconfig6 --file "$CFG/kwinrc" --group Desktops --key Rows 1

  # [Effect-kube-effect] solo se hereda con KUBE_NESTED_INHERIT_EFFECT_SECTION=1.
  if [ "$CONFIG_MODE" = "clean" ] && [ "${KUBE_NESTED_INHERIT_EFFECT_SECTION:-0}" != "1" ]; then
    SAY "sección [Effect-kube-effect] NO heredada (defecto): defaults de instalación (KUBE_NESTED_INHERIT_EFFECT_SECTION=1 hereda la del host)"
  elif [ "$CONFIG_MODE" = "clean" ] && [ -f "$HOST_KWINRC" ]; then
    awk '
        /^\[/ { inGroup = ($0 == "[Effect-kube-effect]") }
        inGroup { print }
    ' "$HOST_KWINRC" >"$CFG/kube-effect-section.tmp"
    if [ -s "$CFG/kube-effect-section.tmp" ]; then
      cat "$CFG/kube-effect-section.tmp" >>"$CFG/kwinrc"
      SAY "ajustes de [Effect-kube-effect] heredados del host"
    else
      SAY "el host no tiene [Effect-kube-effect]: defaults de instalación"
    fi
    rm -f "$CFG/kube-effect-section.tmp"
  fi

  # En modo host se apagan los demás efectos (menos carga y menos ruido); en modo
  # limpio no hay efectos del host que apagar. KUBE_NESTED_KEEP_EFFECTS="blur,screenshot"
  # conserva los que indiques (screenshot hace falta para thumbnails y wallpapers
  # reales).
  if [ "$CONFIG_MODE" = "host" ]; then
    KEEP_EFFECTS="${KUBE_NESTED_KEEP_EFFECTS:-}"
    awk -v keep="$KEEP_EFFECTS" '
        /^\[/ { inGroup = ($0 == "[Plugins]") }
        inGroup && /^[A-Za-z0-9_.-]+Enabled=/ {
            split($0, kv, "=")
            id = kv[1]; sub(/Enabled$/, "", id)
            split(keep, keepList, ",")
            wanted = 0
            for (i in keepList) if (keepList[i] == id) wanted = 1
            print id "Enabled=" (wanted ? "true" : "false")
            next
        }
        { print }
    ' "$CFG/kwinrc" >"$CFG/kwinrc.tmp" && mv "$CFG/kwinrc.tmp" "$CFG/kwinrc"
  fi
  kwriteconfig6 --file "$CFG/kwinrc" --group Plugins --key kube-effectEnabled true
  # 3b. Atajo del anidado. El teclado pasa ANTES por el compositor del host: si el
  #     host tiene kube-effect activo, su "[kwin] Kube Effect=Meta+C" se come la
  #     tecla y dentro del anidado no pasa nada. Si no lo tiene activo, Meta+C
  #     está libre. KUBE_NESTED_SHORTCUT manda siempre.
  HOST_KUBE_ON=$(kreadconfig6 --file "$HOST_KWINRC" --group Plugins \
    --key kube-effectEnabled 2>/dev/null || true)
  if [ -n "${KUBE_NESTED_SHORTCUT:-}" ]; then
    NESTED_SHORTCUT="$KUBE_NESTED_SHORTCUT"
  elif [ "$HOST_KUBE_ON" = "true" ]; then
    NESTED_SHORTCUT="Meta+Shift+C"
  else
    NESTED_SHORTCUT="Meta+C"
  fi
  SAY "atajo del cubo en el anidado: $NESTED_SHORTCUT (host kube-effect=$HOST_KUBE_ON)"
  kwriteconfig6 --file "$CFG/kglobalshortcutsrc" --group kwin --key "Kube Effect" \
    "$NESTED_SHORTCUT,$NESTED_SHORTCUT,Toggle Kube Effect"
  # NO se fuerza el modo de fondo: el anidado prueba la configuración del efecto.
  # Forzar Background=1 (Image) sobre un kwinrc con Background=Video pisa el
  # SkyBox y deja el casco sin pintar.
}

nested_prepare_wallpaper() {
  # 3c. Wallpaper de prueba: un PNG direccional generado en línea (PIL, sin asset
  #    binario en el repo) aplicado al containment de escritorio del anidado.
  #    Plasma no admite un wallpaper distinto por escritorio virtual (org.kde.image
  #    no tiene claves por escritorio), así que el patrón es único y la cara k se
  #    identifica por la app que el paso 5 lanza en ese escritorio. En modo host y
  #    sin plasmashell no se impone nada.
  WP_PNG=""
  WP_STATUS=""
  WP_DIR="$HARNESS_ROOT/wallpaper"
  if [ "$TEST_WP" -eq 0 ]; then
    SAY "wallpaper de prueba desactivado: plasmashell usara el del sistema"
    WP_STATUS="del sistema (desactivado)"
  elif [ "$CONFIG_MODE" = "host" ]; then
    SAY "wallpaper de prueba omitido: KUBE_NESTED_CONFIG=host conserva el tuyo"
    WP_STATUS="del sistema (modo host)"
  elif [ "$PLASMA" -eq 0 ]; then
    SAY "wallpaper de prueba omitido: sin plasmashell no hay escritorio que vestir"
    WP_STATUS="sin escritorio (--no-plasma)"
  elif [ -n "${WP_FILE:-}" ]; then
    # Una imagen propia se copia tal cual: PIL solo hace falta para generar el
    # PNG direccional, no para usarla.
    mkdir -p "$WP_DIR"
    WP_PNG="$WP_DIR/$(basename "$WP_FILE")"
    if cp -f "$WP_FILE" "$WP_PNG" && [ -s "$WP_PNG" ]; then
      SAY "wallpaper propio: $WP_PNG"
      WP_STATUS="de prueba (propio): $WP_PNG"
    else
      SAY "aviso: no pude copiar $WP_FILE; el anidado usara el del sistema"
      WP_STATUS="del sistema (fallo al copiar)"
      WP_PNG=""
    fi
  elif ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import PIL' 2>/dev/null; then
    SAY "aviso: falta python3 o PIL; el anidado usara el wallpaper del sistema"
    WP_STATUS="del sistema (falta python3+PIL)"
  else
    mkdir -p "$WP_DIR"
    WP_PNG="$WP_DIR/directional.png"
    python3 "$LIB_DIR/kwin-nested-wallpaper.py" "$WP_PNG" "$NESTED_WIDTH" "$NESTED_HEIGHT" >/dev/null
    if [ -s "$WP_PNG" ]; then
      SAY "wallpaper de prueba generado: $WP_PNG (${NESTED_WIDTH}x${NESTED_HEIGHT})"
      WP_STATUS="de prueba (direccional): $WP_PNG"
    else
      SAY "aviso: el generador del wallpaper fallo; el anidado usara el del sistema"
      WP_STATUS="del sistema (fallo al generar)"
      WP_PNG=""
    fi
  fi
}

nested_clear_stale_appletsrc() {
  # The config tree is reused across launches, so an appletsrc from a previous run
  # still points at the test PNG even with --no-test-wallpaper. Only files that
  # reference OUR generated wallpaper are removed (plasmashell rebuilds them
  # factory-default); the rm goes through the anchored helper.
  if [ -z "$WP_PNG" ]; then
    while IFS= read -r old_appletsrc; do
      [ -n "$old_appletsrc" ] || continue
      if grep -qF "$HARNESS_ROOT/wallpaper/" "$old_appletsrc" 2>/dev/null; then
        nested_harness_rm_rf "$old_appletsrc"
        SAY "appletsrc previo con wallpaper de prueba borrado: arranca de fabrica"
      fi
    done < <(find "$CFG" -maxdepth 1 -name '*appletsrc*' -type f 2>/dev/null)
  fi
}
