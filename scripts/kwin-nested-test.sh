#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# kube-effect - KWin anidado para probar el cubo a mano.
#
#   ./scripts/kwin-nested-test.sh              # abre el anidado con el efecto
#   ./scripts/kwin-nested-test.sh --no-test-wallpaper # sin wallpaper de prueba
#   ./scripts/kwin-nested-test.sh --help
#
# Abre un escritorio KWin VIRTUAL (ventana 1600x900 sobre tu sesión) como una
# INSTALACIÓN LIMPIA: kwinrc de fábrica, 3 escritorios virtuales
# (KUBE_NESTED_DESKTOPS), una ventana por cara y plasmashell con el panel y el
# wallpaper del sistema. Con KUBE_NESTED_WALLPAPER=test, un WALLPAPER DE PRUEBA
# direccional generado por el propio arnés (cuadrante magenta y marco en la
# esquina superior-izquierda, flecha ARRIBA y rejilla). Plasma no admite un
# wallpaper por escritorio virtual, así que cada escritorio se reconoce por la
# app que el arnés lanza en él (konsole/dolphin/kate por defecto). Los plasmoids
# descargados no se ven (XDG_DATA_HOME temporal).
#
# Dato para la prueba: dentro del anidado Meta+C NO llega (el KWin del host se
# lo queda como atajo global). El arnés registra un atajo propio, por defecto
# Meta+Shift+C (KUBE_NESTED_SHORTCUT=... para cambiarlo).
#
# LOGS EN VIVO: al terminar de arrancar, el script sigue lo que escriben
# kwin_wayland y, si se pidió, plasmashell. Ctrl+C deja de seguir y para el
# anidado entero; --no-follow imprime el resumen y sale.
#
# NO saca capturas: las pruebas las hace el usuario DIRECTAMENTE en la ventana
# anidada, dándole foco y pulsando el atajo del cubo.
#
# Aislamiento (nunca toca tu sesión):
#   * bus D-Bus propio (dbus-run-session)
#   * XDG_CONFIG_HOME temporal con kwinrc DE FÁBRICA (KUBE_NESTED_CONFIG=clean):
#     como una instalación limpia de Plasma; [Effect-kube-effect] NO se hereda
#     (KUBE_NESTED_INHERIT_EFFECT_SECTION=1 la copia del host).
#     El appletsrc también es de fábrica y se le apunta el wallpaper de prueba
#   * XDG_DATA_HOME temporal: no se ven los plasmoids descargados del host y el
#     paquete del efecto se instala ahí, no en ~/.local/share
#   * socket Wayland propio (kube-effect-nested-0)
#   * árbol privado por usuario en ${TMPDIR:-/tmp}/kube-effect-nested-$UID
#     (0700, dueño verificado, symlinks rechazados): config, data, logs, pid
#     y addr. Se reusa entre lanzamientos; solo se borra cuando el arnés
#     detiene su propio anidado (con --no-follow el anidado vive y persiste)
# Para parar: kill del pid que se imprime al final.
#
set -u
SCRIPT_DIR=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd) || exit 1
ROOT_DIR=$(cd -- "$SCRIPT_DIR/.." && pwd) || exit 1
cd "$ROOT_DIR" || exit 1
LIB_DIR="$SCRIPT_DIR/lib"
. "$LIB_DIR/kwin-nested-common.sh" || exit 1
. "$LIB_DIR/kwin-nested-config.sh" || exit 1
. "$LIB_DIR/kwin-nested-run.sh" || exit 1

FOLLOW=1
PLASMA=1
APPS=1
DESKTOPS="${KUBE_NESTED_DESKTOPS:-3}"
NESTED_WIDTH=1600
NESTED_HEIGHT=900
# Extra outputs (KUBE_NESTED_OUTPUTS, default 1): each one is another
# kwin_wayland window on the host, so multi-screen settings can be exercised
# (CursorScreenOnly, the exit click on the other output).
OUTPUTS="${KUBE_NESTED_OUTPUTS:-1}"
OUTPUT_FLAG=""
[ "$OUTPUTS" -gt 1 ] 2>/dev/null && OUTPUT_FLAG="--output-count $OUTPUTS"
# Empty until decided: --no-test-wallpaper forces 0; otherwise the
# KUBE_NESTED_WALLPAPER env (default system) picks.
TEST_WP=""
for argument in "$@"; do
  case "$argument" in
  --no-plasma)
    PLASMA=0
    ;;
  --with-plasma)
    PLASMA=1
    ;;
  --no-apps)
    APPS=0
    ;;
  --all)
    PLASMA=1
    APPS=1
    ;;
  --no-follow)
    FOLLOW=0
    ;;
  --no-test-wallpaper)
    TEST_WP=0
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    echo "error: argumento desconocido: $argument" >&2
    usage >&2
    exit 2
    ;;
  esac
done

if [ -z "$TEST_WP" ]; then
  case "${KUBE_NESTED_WALLPAPER:-system}" in
  test)
    TEST_WP=1
    ;;
  system)
    TEST_WP=0
    ;;
  *)
    # Una RUTA a una imagen: se usa tal cual, sin el patrón direccional (que
    # solo existe para identificar la cara k).
    if [ -f "${KUBE_NESTED_WALLPAPER}" ]; then
      TEST_WP=1
      WP_FILE="${KUBE_NESTED_WALLPAPER}"
    else
      echo "error: KUBE_NESTED_WALLPAPER vale '$KUBE_NESTED_WALLPAPER' (test|system|ruta a una imagen)" >&2
      exit 2
    fi
    ;;
  esac
fi

SOCK="kube-effect-nested-0"
# El backend ffmpeg de QtMultimedia sondea la aceleración por HW al construir el
# MediaPlayer, y uno de esos dispositivos (vaapi) abre el display X11 con
# XOpenDisplay. Dentro del anidado es un bloqueo mutuo: kwin_wayland espera en
# xcb_connect_to_fd a su propio Xwayland, que necesita el bucle de eventos de
# KWin para nacer. Vaciar la lista apaga el sondeo HW.
export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="${QT_FFMPEG_DECODING_HW_DEVICE_TYPES-}"
RUN="$(id -u)"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$RUN}"
HOST_KWINRC="${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc"
SAY() { echo "[$(date +%H:%M:%S)] $*"; }

if [ "$PLASMA" -eq 0 ] && [ "$APPS" -eq 0 ]; then
  SAY "aviso: --no-plasma --no-apps deja el anidado VACÍO: la ventana estará negra hasta que abras el cubo (usa --all para verlo con panel y ventanas)"
fi

if ! nested_harness_root_prepare; then
  SAY "error: la ruta del arnés es insegura; aborta"
  exit 1
fi
CFG="$HARNESS_ROOT/config"
# Data dir propia: una instalación limpia no tiene plasmoids descargados, así
# que el anidado no debe ver los del host (~/.local/share/plasma/plasmoids). El
# paquete del efecto se instala aquí: kpackagetool6 respeta XDG_DATA_HOME.
DATA="$CFG/data"
# XDG_CACHE_HOME también va dentro del árbol: sin él el anidado comparte la
# caché de QML/KWin del host y puede ejecutar QML viejo. QML_DISABLE_DISK_CACHE
# remata el caso: el anidado siempre parsea el paquete que acaba de instalar.
CACHE="$CFG/cache"
STATE="$CFG/state"
mkdir -p "$CFG" "$DATA" "$CACHE" "$STATE"
chmod 700 "$CFG"
ADDR="$HARNESS_ROOT/nested.addr"
PIDFILE="$HARNESS_ROOT/nested.pid"
KWIN_LOG="$HARNESS_ROOT/nested.log"
PLASMA_LOG="$HARNESS_ROOT/plasma.log"
CHILD_PIDS=()

# The tree is removed ONLY when this run stopped its own nested (CLEAN_TREE=1,
# set by Ctrl+C/TERM and by the "compositor ended" path). With --no-follow the
# nested stays alive reading $CFG, and error exits keep the logs, so the tree
# persists; nested_harness_rm_rf refuses anything not anchored to $HARNESS_ROOT.
CLEAN_TREE=0
cleanup_on_exit() {
  [ "$CLEAN_TREE" -eq 1 ] || return 0
  if nested_harness_rm_rf "$HARNESS_ROOT"; then
    SAY "árbol del arnés borrado (config, data y logs): $HARNESS_ROOT"
  fi
}
trap cleanup_on_exit EXIT

# 0. Cerrar un anidado previo (solo si el pidfile apunta a un kwin_wayland).
if [ -f "$PIDFILE" ]; then
  PREVIOUS_PID=$(cat "$PIDFILE" 2>/dev/null || true)
  if is_nested_pid "$PREVIOUS_PID"; then
    SAY "deteniendo el anidado anterior (pid $PREVIOUS_PID)"
    kill "$PREVIOUS_PID" 2>/dev/null || true
    for _ in $(seq 1 20); do
      is_nested_pid "$PREVIOUS_PID" || break
      sleep 0.2
    done
  else
    SAY "aviso: $PIDFILE no apunta a un kwin_wayland vivo; no mato nada"
  fi
fi
rm -f "$RUNTIME_DIR/$SOCK" "$RUNTIME_DIR/$SOCK.lock" "$ADDR"

# 2. Instalar el efecto en la data aislada: solo el anidado lo encuentra.
# --install refuses an existing package and --upgrade can report success without
# writing the tree, so: remove first, install, then prove the metadata landed
# where the nested compositor reads it.
rm -rf "$DATA/kwin/effects/kube-effect"
if XDG_DATA_HOME="$DATA" kpackagetool6 --type KWin/Effect --install "$(pwd)/package/" >/dev/null 2>&1; then
  SAY "efecto instalado en $DATA"
else
  SAY "aviso: no pude instalar el efecto; usa 'kpackagetool6 --type KWin/Effect --install package/'"
fi
[ -f "$DATA/kwin/effects/kube-effect/metadata.json" ] || SAY "ERROR: el paquete no quedó instalado en $DATA"

nested_configure_kwinrc
nested_prepare_wallpaper
nested_clear_stale_appletsrc
nested_launch_compositor
nested_verify_effect_loaded
nested_start_plasmashell
nested_launch_apps
nested_print_summary
nested_follow_logs
