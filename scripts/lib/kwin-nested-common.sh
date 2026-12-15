# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Helpers for scripts/kwin-nested-test.sh: usage, private harness tree, PIDs.

usage() {
  cat <<'EOF'
uso: scripts/kwin-nested-test.sh [--no-plasma] [--no-apps]
                      [--no-follow] [--no-test-wallpaper] [--help]

  Por defecto: como una INSTALACIÓN LIMPIA de Plasma (kwinrc de fábrica,
  KUBE_NESTED_DESKTOPS escritorios virtuales, 3 = el mínimo que el acuario
  Atlantis necesita), una ventana por cara y plasmashell con el panel y el
  wallpaper del sistema. Con KUBE_NESTED_WALLPAPER=test se genera un WALLPAPER
  DE PRUEBA direccional (cuadrante magenta y marco en la esquina
  superior-izquierda, flecha ARRIBA y rejilla cada 100 px) y se lanza una app
  distinta por escritorio.
  Los plasmoids DESCARGADOS no se cargan: el anidado usa XDG_DATA_HOME
  temporal, así que ni ~/.local/share/plasma/plasmoids (ni sus errores)
  aparece en la prueba; solo lo que trae el paquete del sistema.

  --no-plasma     no lanza plasmashell: sin panel ni wallpaper de escritorio
                  (queda el casco del efecto y las ventanas; log más corto)
  --with-plasma   explícito (ya es el defecto)
  --no-apps       no lanza ventanas (las caras salen vacías)
  --all           plasmashell + ventanas (es el defecto)
  --no-follow     no sigue los logs: imprime el resumen y termina (el anidado
                  sigue vivo; se para con el 'kill' que imprime)
  (KUBE_NESTED_WALLPAPER=ruta)  usa una imagen concreta en lugar del wallpaper
                  del sistema
  -h, --help      muestra esta ayuda

Variables de entorno:
  KUBE_NESTED_LOG_RULES=<reglas>  QT_LOGGING_RULES del anidado. Por defecto
                  kwin*=true (compositor) con portales/systemd/SQL apagados.
                  "*=true" enciende también qt.qml.* y ahoga el anidado con
                  miles de líneas/s: úsalo solo para cazar un fallo concreto
  KUBE_NESTED_INHERIT_EFFECT_SECTION=1
                  hereda [Effect-kube-effect] del kwinrc del host. Por defecto
                  (0) NO se hereda: el efecto arranca con los defaults de
                  instalación del esquema (espejo puro + panorama 360 incluido)
  KUBE_NESTED_WAYLAND_DEBUG=1  vuelca tambien el protocolo Wayland
                  (millares de lineas; solo para cazar deadlocks de eventos)
  KUBE_NESTED_IMPORT_TRACE=1  deja QML_IMPORT_TRACE=1 en el anidado (miles de
                  lineas de resolucion de tipos; solo para depurar imports)
  KUBE_NESTED_CONFIG=clean|host
                  clean (defecto): config de FÁBRICA, como una instalación limpia
                  de Plasma ([Effect-kube-effect] no se hereda salvo
                  KUBE_NESTED_INHERIT_EFFECT_SECTION=1)
                  host: copia el kwinrc completo del host y apaga los demás efectos
  KUBE_NESTED_KEEP_EFFECTS="blur,screenshot"
                  solo en modo host: conserva esos efectos
  KUBE_NESTED_SHORTCUT="Meta+Shift+C"
                  atajo con el que se abre el cubo DENTRO del anidado. Meta+C
                  no sirve: el KWin del host lo tiene como atajo global y se lo
                  queda antes de que la ventana anidada reciba la tecla
  KUBE_NESTED_APPS="konsole dolphin kate"
                  lista de ventanas a repartir entre los escritorios
  KUBE_NESTED_WALLPAPER=test|system|ruta
                  system (defecto): wallpaper del sistema
                  test: wallpaper direccional generado en línea (solo con
                  plasmashell y KUBE_NESTED_CONFIG=clean)
                  ruta: una imagen concreta
EOF
}

# Private per-uid harness root under ${TMPDIR:-/tmp}: 0700, owner-verified,
# symlinks refused, every rm -rf anchored, because a fixed /tmp name could be
# pre-created or symlinked by any local user to hijack the nested config and the
# cleanup. The name is deterministic (uid-suffixed) on purpose: the data dir
# keeps the installed effect package and --no-follow leaves a live nested
# reading $CFG, so the tree must survive across runs (no fresh mktemp -d).
nested_harness_root_prepare() {
  local tmpbase="${TMPDIR:-/tmp}"
  tmpbase="${tmpbase%/}"
  [ -n "$tmpbase" ] || tmpbase="/tmp"
  HARNESS_ROOT="$tmpbase/kube-effect-nested-$(id -u)"

  if [ -L "$HARNESS_ROOT" ]; then
    printf 'error: %s es un symlink; otro usuario podria secuestrar la config del anidado\n' \
      "$HARNESS_ROOT" >&2
    HARNESS_ROOT=""
    return 1
  fi
  if [ -e "$HARNESS_ROOT" ] && { [ ! -d "$HARNESS_ROOT" ] || [ ! -O "$HARNESS_ROOT" ]; }; then
    printf 'error: %s existe y no es un directorio del uid %s\n' \
      "$HARNESS_ROOT" "$(id -u)" >&2
    HARNESS_ROOT=""
    return 1
  fi
  # -m 700 covers the leaf from the first instant (no window where someone else
  # could plant a symlink inside); with -p the intermediate dirs of an unusual
  # TMPDIR keep the umask, and only the leaf holds our state. The chmod below
  # normalises a pre-existing dir of ours with laxer bits.
  # shellcheck disable=SC2174
  if ! mkdir -m 700 -p "$HARNESS_ROOT" 2>/dev/null; then
    printf 'error: no pude crear %s\n' "$HARNESS_ROOT" >&2
    HARNESS_ROOT=""
    return 1
  fi
  chmod 700 "$HARNESS_ROOT"
  # Re-verify after creation before anything is written inside.
  if [ -L "$HARNESS_ROOT" ] || [ ! -d "$HARNESS_ROOT" ] || [ ! -O "$HARNESS_ROOT" ]; then
    printf 'error: %s no quedo como directorio propio; aborto\n' "$HARNESS_ROOT" >&2
    HARNESS_ROOT=""
    return 1
  fi
  return 0
}

# rm -rf anchored to the harness root: every argument must be $HARNESS_ROOT
# itself or live under it, and the root must still be a real directory owned
# by us. Empty or foreign arguments are refused, so a cleared/unset variable
# can never reach rm -rf.
nested_harness_rm_rf() {
  local target
  [ -n "${HARNESS_ROOT:-}" ] || return 1
  if [ -L "$HARNESS_ROOT" ] || [ ! -d "$HARNESS_ROOT" ] || [ ! -O "$HARNESS_ROOT" ]; then
    return 1
  fi
  # Compare RESOLVED paths: a textual prefix test accepts
  # "$HARNESS_ROOT/../elsewhere" and would rm outside the tree, while a literal
  # ".." guard breaks a legitimate TMPDIR that contains one. readlink -f also
  # resolves the existing part of a not-yet-written path.
  local root_real target_real
  root_real=$(readlink -f "$HARNESS_ROOT" 2>/dev/null)
  [ -n "$root_real" ] || return 1
  for target in "$@"; do
    target_real=$(readlink -f "$target" 2>/dev/null)
    case "$target_real" in
    "$root_real" | "$root_real"/*) ;;
    *)
      printf 'error: me niego a borrar %s (fuera de %s)\n' \
        "$target" "$root_real" >&2
      return 1
      ;;
    esac
  done
  rm -rf -- "$@"
}

# A pid from the harness pidfile is only our nested KWin when it is numeric AND
# its comm is kwin_wayland: a stale pidfile could otherwise name (and kill) any
# process. The inner shell writes it right before "exec kwin_wayland", so it
# holds the compositor and not dbus-run-session.
is_nested_pid() {
  case "$1" in
  '' | *[!0-9]*) return 1 ;;
  esac
  ps -o comm= -p "$1" 2>/dev/null | grep -q 'kwin_wayland'
}

# Stops everything this script started: sample apps, plasmashell, the KCM and
# finally the compositor (TERM, then KILL after 4 s).
stop_nested() {
  local pid
  for pid in ${CHILD_PIDS[@]+"${CHILD_PIDS[@]}"}; do
    kill "$pid" 2>/dev/null || true
  done
  if is_nested_pid "$NESTED_PID"; then
    kill "$NESTED_PID" 2>/dev/null || true
    for _ in $(seq 1 20); do
      is_nested_pid "$NESTED_PID" || break
      sleep 0.2
    done
    is_nested_pid "$NESTED_PID" && kill -9 "$NESTED_PID" 2>/dev/null || true
  fi
  rm -f "$PIDFILE" "$ADDR" "$RUNTIME_DIR/$SOCK" "$RUNTIME_DIR/$SOCK.lock"
}
