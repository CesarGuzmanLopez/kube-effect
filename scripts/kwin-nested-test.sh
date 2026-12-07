#!/usr/bin/env bash
# kube-effect — KWin ANIDADO para probar el cubo A MANO.
#
#   ./scripts/kwin-nested-test.sh              # abre el anidado con el efecto
#   ./scripts/kwin-nested-test.sh --no-test-wallpaper # wallpaper del sistema
#   ./scripts/kwin-nested-test.sh --help
#
# Abre un escritorio KWin VIRTUAL (ventana 1600x900 sobre tu sesión) como si
# fuera una INSTALACIÓN LIMPIA: kwinrc de fábrica, 3 escritorios virtuales (KUBE_NESTED_DESKTOPS), una
# ventana por cara y plasmashell con el panel y un WALLPAPER DE PRUEBA
# direccional generado por el propio arnés (izquierda/derecha/arriba/abajo,
# cuadrante magenta y rejilla; --no-test-wallpaper vuelve al wallpaper
# del sistema). Plasma no admite un wallpaper por escritorio virtual (KDE bug
# 155150), así que cada escritorio se reconoce por la app que el arnés lanza
# en él (konsole/dolphin/kate por defecto). Los plasmoids descargados no se
# ven (XDG_DATA_HOME temporal), así que sus errores no ensucian la prueba.
#
# Dato para la prueba: dentro del anidado Meta+C NO llega (el KWin del host se
# lo queda como atajo global). El arnés registra un atajo propio, por defecto
# Meta+Shift+C (KUBE_NESTED_SHORTCUT=... para cambiarlo). Alternativa: el borde
# superior con el puntero capturado (Ctrl derecho captura/suelta).
#
# LOGS EN VIVO: al terminar de arrancar, el script se queda siguiendo lo que
# escriben kwin_wayland y, si se pidieron, plasmashell y el KCM del anidado.
# Ctrl+C para TODO: deja de seguir y para el anidado entero.
# --no-follow imprime el resumen y sale.
#
# NO saca capturas de pantalla. El usuario hace las pruebas DIRECTAMENTE en esa
# ventana anidada: le da foco y pulsa Meta+C para abrir/cerrar el cubo.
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
# se aconseja cerrar el anterior proceso para que no se consuma muchos recursos
#
set -u
cd "$(dirname "$0")/.." || exit 1

usage() {
  cat <<'EOF'
uso: scripts/kwin-nested-test.sh [--no-plasma] [--no-apps]
                      [--no-follow] [--no-test-wallpaper] [--help]

  Por defecto: como una INSTALACIÓN LIMPIA de Plasma — kwinrc de fábrica,
  escritorios virtuales (KUBE_NESTED_DESKTOPS, 3 por defecto: el mínimo que el
  acuario Atlantis necesita), una ventana por
  cara y plasmashell con el panel y un
  WALLPAPER DE PRUEBA direccional generado al arrancar (IZQ/DER/ARR/ABA en los
  bordes, cuadrante magenta en la esquina superior-izquierda
  y rejilla cada 100 px) más una app distinta por escritorio.
  Sirve para ver de un vistazo rotaciones y espejos de caras y tapas, por
  dónde asoma el casco y que la cara k muestra el escritorio k.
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
  (KUBE_NESTED_WALLPAPER=ruta)  usa una imagen concreta; por defecto el sistema
                  wallpaper por defecto de Plasma
  -h, --help      muestra esta ayuda

Variables de entorno:
  KUBE_NESTED_LOG_RULES=<reglas>  QT_LOGGING_RULES del anidado. Por defecto
                  kwin*=true (compositor) con portales/systemd/SQL apagados.
                  "*=true" enciende también qt.qml.* y ahoga el anidado con
                  miles de líneas/s: úsalo solo para cazar un fallo concreto
  KUBE_NESTED_INHERIT_EFFECT_SECTION=1
                  hereda [Effect-kube-effect] del kwinrc del host (el
                  comportamiento antiguo). Por defecto (0) NO se hereda: el
                  efecto arranca con los defaults de instalación del esquema
                  (espejo puro + panorama 360 incluido)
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
  KUBE_NESTED_WALLPAPER=system|ruta
                  test (defecto): wallpaper direccional generado en línea
                  (solo con plasmashell y KUBE_NESTED_CONFIG=clean)
                  system: wallpaper del sistema (defecto); ruta: una imagen
EOF
}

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
    # Una RUTA a una imagen: se usa tal cual (capturas de pantalla con un fondo
    # decente). Sin el patrón direccional, que solo existe para identificar la
    # cara k en las pruebas.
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
# El backend ffmpeg de QtMultimedia sondea dispositivos de aceleración por HW al
# construir el MediaPlayer, y uno de ellos (vaapi) abre el X11 display con
# XOpenDisplay. Dentro del anidado eso es un bloqueo MUTUO: el hilo principal de
# kwin_wayland se queda en xcb_connect_to_fd esperando a su propio Xwayland, y
# ese Xwayland necesita el bucle de eventos de KWin para terminar de nacer. El
# resultado es el "se traba, no lanza el efecto y no hay nada en el log" (pila:
# QuickSceneEffect::addScreen → QQuickMediaPlayer → av_hwdevice_ctx_create →
# XOpenDisplay → __poll). Vaciar la lista deja el sondeo HW apagado y el
# MediaPlayer se construye sin tocar X11.
export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="${QT_FFMPEG_DECODING_HW_DEVICE_TYPES-}"
RUN="$(id -u)"
SAY() { echo "[$(date +%H:%M:%S)] $*"; }

if [ "$PLASMA" -eq 0 ] && [ "$APPS" -eq 0 ]; then
  SAY "aviso: --no-plasma --no-apps deja el anidado VACÍO: la ventana estará negra hasta que abras el cubo (usa --all para verlo con panel y ventanas)"
fi

# Private per-uid harness root under ${TMPDIR:-/tmp}: 0700, owner-verified,
# symlinks refused, every rm -rf anchored — a fixed /tmp name could be
# pre-created or symlinked by any local user to hijack the nested config, the
# logs and the cleanup. Reuse across runs is PRESERVED on purpose: the data
# dir keeps the installed effect package (kpackagetool6 --upgrade stays
# incremental) and --no-follow leaves a live nested reading $CFG, so the name
# is deterministic (uid-suffixed) instead of a fresh mktemp -d. The helpers
# below are inline: this is the only shell script of its kind in the repo.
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
  # -m 700 covers the leaf from the very first instant (no 0755 window
  # where someone else could plant a symlink inside); with -p, intermediate
  # dirs of an unusual TMPDIR keep the umask, which is fine because only
  # the leaf holds our state. The chmod below normalises a pre-existing dir
  # of ours that had laxer bits. Safe: the checks above prove it is our own
  # real directory, never a link.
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
  # Anchor on the RESOLVED root, and compare resolved targets. A textual
  # prefix test is not enough: "$HARNESS_ROOT/../elsewhere" starts with
  # "$HARNESS_ROOT/" and would rm OUTSIDE the tree (reproduced: a sibling
  # directory was removed with rc=0). Resolving is also what keeps a
  # legitimate TMPDIR that contains ".." working - a literal ".." guard
  # would refuse "$HARNESS_ROOT/config" whenever the root path itself
  # carried one. readlink -f resolves the existing part of a missing path
  # too, so "$CFG/kwinrc" before it is written still compares correctly.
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

if ! nested_harness_root_prepare; then
  SAY "error: la ruta del arnés es insegura; aborta"
  exit 1
fi
CFG="$HARNESS_ROOT/config"
# Data dir propia: una instalación limpia no tiene plasmoids descargados, así que
# el anidado tampoco debe ver los del host (~/.local/share/plasma/plasmoids).
# El paquete del efecto se instala aquí: kpackagetool6 respeta XDG_DATA_HOME.
# Se pasa por línea de mando a cada proceso del anidado.
DATA="$CFG/data"
# XDG_CACHE_HOME también va dentro del árbol: sin él el anidado comparte la
# caché de QML/KWin del host y puede ejecutar QML VIEJO (un main.qml que ya se
# corrigió sigue fallando dentro del anidado). QML_DISABLE_DISK_CACHE remata el
# caso: el anidado siempre parsea el paquete que acaba de instalar.
CACHE="$CFG/cache"
STATE="$CFG/state"
mkdir -p "$CFG" "$DATA" "$CACHE" "$STATE"
chmod 700 "$CFG"
ADDR="$HARNESS_ROOT/nested.addr"
PIDFILE="$HARNESS_ROOT/nested.pid"
KWIN_LOG="$HARNESS_ROOT/nested.log"
PLASMA_LOG="$HARNESS_ROOT/plasma.log"
CHILD_PIDS=()

# Exit cleanup: the tree is removed ONLY when this run stopped its own nested
# (CLEAN_TREE=1, set by Ctrl+C/TERM and by the "compositor ended" path).
# With --no-follow the nested stays alive reading $CFG so the tree persists
# The nested tree persists with --no-follow, and error exits keep logs for forensics.
# nested_harness_rm_rf refuses anything not anchored to $HARNESS_ROOT.
CLEAN_TREE=0
cleanup_on_exit() {
  [ "$CLEAN_TREE" -eq 1 ] || return 0
  if nested_harness_rm_rf "$HARNESS_ROOT"; then
    SAY "árbol del arnés borrado (config, data y logs): $HARNESS_ROOT"
  fi
}
trap cleanup_on_exit EXIT

# A pid read from the harness pidfile is only our nested KWin when it is
# numeric AND its comm is kwin_wayland: a stale pidfile could otherwise name
# (and kill) any process.
# The pidfile is written by the inner shell right before "exec kwin_wayland", so
# it holds the compositor itself and not dbus-run-session.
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
  rm -f "$PIDFILE" "$ADDR" "/run/user/$RUN/$SOCK" "/run/user/$RUN/$SOCK.lock"
}

# 0. Cerrar un anidado previo (solo si el pidfile apunta a un kwin_wayland).
if [ -f "$PIDFILE" ]; then
  PREVIOUS_PID=$(cat "$PIDFILE" 2>/dev/null || true)
  if is_nested_pid "$PREVIOUS_PID"; then
    SAY "deteniendo el anidado anterior (pid $PREVIOUS_PID)"
    kill "$PREVIOUS_PID" 2>/dev/null || true
    sleep 1
  else
    SAY "aviso: $PIDFILE no apunta a un kwin_wayland vivo; no mato nada"
  fi
fi
rm -f "/run/user/$RUN/$SOCK" "/run/user/$RUN/$SOCK.lock" "$ADDR"

# 2. Instalar el efecto en la data aislada (para que el anidado lo encuentre,
#    y solo él: el host no se entera de esta copia).
# --upgrade can report success without writing the isolated tree and
# --install refuses an existing package: remove first, install, then prove the
# metadata landed where the nested compositor reads it.
rm -rf "$DATA/kwin/effects/kube-effect"
if XDG_DATA_HOME="$DATA" kpackagetool6 --type KWin/Effect --install "$(pwd)/package/" >/dev/null 2>&1; then
  SAY "efecto instalado en $DATA"
else
  SAY "aviso: no pude instalar el efecto; usa 'kpackagetool6 --type KWin/Effect --install package/'"
fi
[ -f "$DATA/kwin/effects/kube-effect/metadata.json" ] || SAY "ERROR: el paquete no quedó instalado en $DATA"

# 3. Config del anidado. KUBE_NESTED_CONFIG=clean (defecto) = FÁBRICA: no se
#    copia tu kwinrc, así que el anidado se comporta como una instalación limpia
#    de Plasma (sin tus efectos, atajos ni ajustes personales). La sección
#    [Effect-kube-effect] tampoco se hereda por defecto: el efecto arranca con
#    los defaults de instalación del esquema (KUBE_NESTED_INHERIT_EFFECT_SECTION=1
#    la copia del host, el comportamiento antiguo). KUBE_NESTED_CONFIG=host =
#    kwinrc completo del host y todos los demás efectos apagados.
nested_harness_rm_rf "$CFG/kwinrc" "$CFG/kwinrc.tmp"
CONFIG_MODE="${KUBE_NESTED_CONFIG:-clean}"

case "$CONFIG_MODE" in
clean)
  SAY "config de fábrica (KUBE_NESTED_CONFIG=clean)"
  ;;
host)
  SAY "config heredada del host (KUBE_NESTED_CONFIG=host)"
  [ -f "$HOME/.config/kwinrc" ] && cp "$HOME/.config/kwinrc" "$CFG/kwinrc"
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

# En limpio: la sección del efecto NO se hereda por defecto — el anidado
# arranca con los defaults de instalación del esquema (espejo puro + panorama
# incluido), como una instalación de la tienda. KUBE_NESTED_INHERIT_EFFECT_SECTION=1
# la copia del host (comportamiento antiguo) para probar TU configuración.
if [ "$CONFIG_MODE" = "clean" ] && [ "${KUBE_NESTED_INHERIT_EFFECT_SECTION:-0}" != "1" ]; then
  SAY "sección [Effect-kube-effect] NO heredada (defecto): defaults de instalación (KUBE_NESTED_INHERIT_EFFECT_SECTION=1 hereda la del host)"
elif [ "$CONFIG_MODE" = "clean" ] && [ -f "$HOME/.config/kwinrc" ]; then
  awk '
        /^\[/ { inGroup = ($0 == "[Effect-kube-effect]") }
        inGroup { print }
    ' "$HOME/.config/kwinrc" >"$CFG/kube-effect-section.tmp"
  if [ -s "$CFG/kube-effect-section.tmp" ]; then
    cat "$CFG/kube-effect-section.tmp" >>"$CFG/kwinrc"
    SAY "ajustes de [Effect-kube-effect] heredados del host"
  else
    SAY "el host no tiene [Effect-kube-effect]: defaults de instalación"
  fi
  rm -f "$CFG/kube-effect-section.tmp"
fi

# NO se fuerzan bordes de pantalla. El puntero virtual del anidado arranca
# en la esquina superior izquierda, o sea SOBRE el borde superior: con
# BorderActivate=1 el ScreenEdgeHandler disparaba solo y el cubo se abria y
# se cerraba sin tocar nada (parecia un efecto inestable). La via de
# activacion del anidado es el atajo del paso 3b.
if [ "$CONFIG_MODE" = "clean" ]; then
  SAY "sin bordes de pantalla forzados (el puntero del anidado vive en la esquina: un borde dispararia solo)"
fi

# En modo host se apagan los demás efectos (menos carga y menos ruido); en modo
# limpio no hay efectos del host que apagar. KUBE_NESTED_KEEP_EFFECTS="blur,"
# "screenshot" conserva los que indiques (screenshot hace falta para thumbnails
# y wallpapers reales).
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
# 3b. Atajo del anidado. Con o sin captura de puntero, el teclado pasa ANTES por
#     el compositor del host: si el host tiene kube-effect activo, su KWin tiene
#     "[kwin] Kube Effect=Meta+C" registrado y se come la tecla, así que dentro
#     del anidado no pasa nada. Si el host NO lo tiene activo, Meta+C está libre
#     y es lo más cómodo. KUBE_NESTED_SHORTCUT manda siempre.
HOST_KUBE_ON=$(kreadconfig6 --file "$HOME/.config/kwinrc" --group Plugins \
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
# Forzar Background=1 (Image) sobre un kwinrc con Background=Video y SkyBox
# apuntando a un .mp4 dejaba el casco sin pintar y parecía un fallo del efecto.

# 3c. Wallpaper de prueba: un PNG direccional generado en línea (PIL, sin
#    asset binario en el repo) aplicado al containment de escritorio del
#    anidado. Plasma no admite un wallpaper distinto por escritorio virtual
#    (sin claves por escritorio en el plugin org.kde.image; upstream abierto:
#    KDE bug 155150), así que el patrón direccional es ÚNICO y la cara k se
#    identifica por la app que el paso 5 lanza en ese escritorio. En modo host
#    y sin plasmashell no se impone nada.
WP_PNG=""
WP_STATUS=""
if [ "$TEST_WP" -eq 0 ]; then
  SAY "wallpaper de prueba desactivado: plasmashell usara el del sistema"
  WP_STATUS="del sistema (desactivado)"
elif [ "$CONFIG_MODE" = "host" ]; then
  SAY "wallpaper de prueba omitido: KUBE_NESTED_CONFIG=host conserva el tuyo"
  WP_STATUS="del sistema (modo host)"
elif [ "$PLASMA" -eq 0 ]; then
  SAY "wallpaper de prueba omitido: sin plasmashell no hay escritorio que vestir"
  WP_STATUS="sin escritorio (--no-plasma)"
elif ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import PIL' 2>/dev/null; then
  SAY "aviso: falta python3 o PIL; el anidado usara el wallpaper del sistema"
  WP_STATUS="del sistema (falta python3+PIL)"
else
  WP_DIR="$HARNESS_ROOT/wallpaper"
  mkdir -p "$WP_DIR"
  if [ -n "${WP_FILE:-}" ]; then
    WP_PNG="$WP_DIR/$(basename "$WP_FILE")"
    cp -f "$WP_FILE" "$WP_PNG"
    SAY "wallpaper propio: $WP_FILE"
  else
    WP_PNG="$WP_DIR/directional.png"
    python3 - "$WP_PNG" "$NESTED_WIDTH" "$NESTED_HEIGHT" <<'PYW' >/dev/null
from PIL import Image, ImageDraw, ImageFont
import sys
out, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
img = Image.new("RGB", (w, h), (18, 32, 64))
d = ImageDraw.Draw(img)
step = 100
for x in range(0, w, step):
    d.line([(x, 0), (x, h)], fill=(40, 70, 120), width=1)
for y in range(0, h, step):
    d.line([(0, y), (w, y)], fill=(40, 70, 120), width=1)
d.rectangle([0, 0, w // 2, h // 2], fill=(30, 90, 150))
d.polygon([(w // 2, 8), (w // 2 - 40, 90), (w // 2 + 40, 90)], fill=(240, 240, 60))
d.rectangle([8, 8, 60, 60], outline=(240, 80, 80), width=6)
try:
    f = ImageFont.truetype("DejaVuSans-Bold.ttf", max(28, h // 20))
except Exception:
    f = ImageFont.load_default()
d.text((w // 2 - 150, h - 80), "ARRIBA", fill=(255, 255, 255), font=f)
img.save(out)
PYW
  fi
  if [ -s "$WP_PNG" ]; then
    SAY "wallpaper de prueba generado: $WP_PNG (${NESTED_WIDTH}x${NESTED_HEIGHT})"
    WP_STATUS="de prueba (direccional): $WP_PNG"
  else
    SAY "aviso: el generador del wallpaper fallo; el anidado usara el del sistema"
    WP_STATUS="del sistema (fallo al generar)"
    WP_PNG=""
  fi
fi

# Undo a wallpaper patch from an earlier run: the config tree is REUSED across
# launches, so a stale appletsrc would keep pointing at the test PNG even with
# --no-test-wallpaper. Only files that reference OUR generated wallpaper are
# removed (plasmashell rebuilds them factory-default on the next start); the
# rm goes through the anchored helper.
if [ -z "$WP_PNG" ]; then
  while IFS= read -r old_appletsrc; do
    [ -n "$old_appletsrc" ] || continue
    if grep -qF "$HARNESS_ROOT/wallpaper/" "$old_appletsrc" 2>/dev/null; then
      nested_harness_rm_rf "$old_appletsrc"
      SAY "appletsrc previo con wallpaper de prueba borrado: arranca de fabrica"
    fi
  done < <(find "$CFG" -maxdepth 1 -name '*appletsrc*' -type f 2>/dev/null)
fi

# 4. Arrancar el KWin anidado en una ventana 1600x900, bus privado. SOLO
#    Wayland: sin --xwayland. El proyecto no apunta a X11, y levantar un Xwayland
#    dentro del anidado abre un bloqueo mutuo con el sondeo HW de ffmpeg (ver el
#    export QT_FFMPEG_DECODING_HW_DEVICE_TYPES de arriba).
#    Logs COMPLETOS del compositor: Qt calla por defecto las categorias debug/
#    info (qt.qml.*, KWin.*), asi que se fuerzan todas y el patron anade tiempo,
#    tipo y categoria a cada linea (sin ellos un console.warn o un binding loop
#    quedan ilegibles o perdidos). KUBE_NESTED_LOG_RULES sustituye la regla; lo
#    que siempre se apaga es el sondeo de portales/systemd (el bus privado no
#    responde nunca) y qt.sql (spam del reloj de Plasma).
# OJO: "*=true" NO. Enciende también qt.qml.* (resolución de tipos, bindings)
# e imágenes: medido >3.000 líneas/s que bloquean el compositor anidado y
# entierran el error que se busca. El console.warn del efecto no necesita
# reglas (siempre sale), así que solo se encienden las categorías de KWin.
LOG_RULES="${KUBE_NESTED_LOG_RULES:-kwin*=true;qt.qpa.services=false;qt.core.settings=false;qt.sql*=false}"
# QML_IMPORT_TRACE=1 vuelca miles de líneas de resolución de tipos en CADA
# carga/activación y falsea el tiempo de arranque: opt-in con
# KUBE_NESTED_IMPORT_TRACE=1, nunca de fábrica. Se expande con ${var:+...}
# (un array vacío entrecomillado rompe la lista de asignaciones de entorno:
# el resto de VAR=... pasa a ser argumentos y el shell intenta ejecutarlos).
LOG_PATTERN='[%{time process} %{type} %{category}@%{file}:%{line}] %{message}'
# WAYLAND_DEBUG=1 vuelca cada pedido/evento del protocolo (millares de lineas
# por segundo): solo a demanda, no de fabrica.
[ -n "${KUBE_NESTED_WAYLAND_DEBUG:-}" ] && export WAYLAND_DEBUG=1
# Qt gates local-file XMLHttpRequest reads behind QML_XHR_ALLOW_FILE_READ; the
# in-effect glTF animation player needs it to parse the user's .glb. Scoped to
# the nested compositor only (the host session keeps its own environment).
# Opt-in, EXPORTADO una vez: un ${var:+...} suelto en la lista de asignaciones
# de entorno deja una palabra vacía y bash interpreta el siguiente VAR=... como
# el comando ("QML_XHR_ALLOW_FILE_READ=1: orden no encontrada").
if [ -n "${KUBE_NESTED_IMPORT_TRACE:-}" ]; then
  SAY "QML_IMPORT_TRACE activado: traza de imports en el log (mucho ruido)"
  export QML_IMPORT_TRACE=1
fi
SAY "arrancando KWin anidado (ventana ${NESTED_WIDTH}x${NESTED_HEIGHT}, solo Wayland, logs completos)..."
XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$CFG" XDG_CACHE_HOME="$CACHE" XDG_STATE_HOME="$STATE" \
  WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}" QML_DISABLE_DISK_CACHE=1 \
  QT_LOGGING_RULES="$LOG_RULES" QT_MESSAGE_PATTERN="$LOG_PATTERN" \
  QML_XHR_ALLOW_FILE_READ="${QML_XHR_ALLOW_FILE_READ:-1}" \
  KDE_DISABLE_KDEBUGSETUP=1 setsid \
  dbus-run-session -- \
  sh -c 'echo $$ > "$1"; echo "$DBUS_SESSION_BUS_ADDRESS" > "$2"; shift 2; exec kwin_wayland --socket "$1" --no-lockscreen --width "$2" --height "$3" $4' _ \
  "$PIDFILE" "$ADDR" "$SOCK" "$NESTED_WIDTH" "$NESTED_HEIGHT" "$OUTPUT_FLAG" \
  >"$KWIN_LOG" 2>&1 </dev/null &
NESTED_PID=$!

for _ in $(seq 1 30); do
  [ -s "$ADDR" ] && break
  sleep 1
done
NBA=$(cat "$ADDR" 2>/dev/null || true)
if [ -z "$NBA" ]; then
  SAY "error: el bus del anidado no arrancó; mira $KWIN_LOG"
  exit 1
fi
# The pidfile now carries the compositor pid (written by the inner sh before
# exec): $! is only dbus-run-session, so cleanup targets the compositor pid.
NESTED_PID=$(cat "$PIDFILE" 2>/dev/null || true)
SAY "nested pid=$NESTED_PID bus=$NBA socket=$SOCK"

# 4b. El efecto TIENE que cargar: KWin se queda con un main.qml que falló, el
#     anidado pinta negro y no avisa de nada ("está trabado, no muestra nada").
#     Se consulta isEffectLoaded y, si no carga, se imprime el error REAL del
#     compositor anidado (su journal, filtrado por pid) para no adivinar.
effect_loaded() {
  [ "$(busctl --address="$NBA" call org.kde.KWin /Effects org.kde.kwin.Effects \
    isEffectLoaded s kube-effect 2>/dev/null | awk '{print $2}')" = "true" ]
}
for _ in $(seq 1 24); do
  effect_loaded && break
  sleep 0.5
done
if effect_loaded; then
  SAY "efecto kube-effect CARGADO en el anidado"
else
  if [ "$(busctl --address="$NBA" call org.kde.KWin /Effects org.kde.kwin.Effects \
    isEffectSupported s kube-effect 2>/dev/null | awk '{print $2}')" = "true" ]; then
    SAY "ERROR: kube-effect está instalado pero KWin NO lo pudo cargar (el cubo no abrirá):"
  else
    SAY "ERROR: kube-effect no está instalado/soportado en el anidado (revisa kpackagetool6):"
  fi
  journalctl --user _PID="$NESTED_PID" -p warning -n 12 --no-pager 2>/dev/null | sed 's/^/     /'
  tail -n 12 "$KWIN_LOG" 2>/dev/null | sed 's/^/     /'
fi

# 5. plasmashell dentro del anidado: panel y wallpaper. Con XDG_DATA_HOME
#    temporal no se carga ningún plasmoid descargado (ni sus errores con Plasma
#    6.8): solo los de /usr/share. Para quitarlo: --no-plasma.
#    Con wallpaper de prueba el arranque va en DOS ETAPAS: (1) plasmashell
#    arranca con config limpia y escribe él mismo su appletsrc de fábrica en
#    $CFG (así no hay que adivinar el id del containment ni el vínculo con la
#    actividad/pantalla); (2) se para, se le pone el PNG al containment del
#    escritorio con las claves medidas del host —
#    [Containments][N] wallpaperplugin=org.kde.image y
#    [Containments][N][Wallpaper][org.kde.image][General] Image=file://... —
#    y se relanza leyendo esa config.
start_plasmashell() {
  # Ruido ajeno al cubo, silenciado SOLO en el shell del anidado: Qt 6.12 avisa
  # "Final member StackingOrder is overridden in class QQmlDMAbstractItemModelData"
  # cada vez que un applet de Plasma monta un delegate sobre el WindowModel de
  # KWin (el rol viene marcado final en C++). 20 avisos, todos
  # de plasmashell y 0 de kwin_wayland, o sea ni del efecto ni de KWin. No se
  # puede arreglar desde aquí (es de plasma-workspace/Qt); taparlo en el log del
  # anidado deja legible lo que sí importa (las líneas kube-effect:).
  # Si el usuario trae sus propias QT_LOGGING_RULES se conservan detrás.
  local rules="qt.qml.propertyCache.append=false${QT_LOGGING_RULES:+;$QT_LOGGING_RULES}"
  DBUS_SESSION_BUS_ADDRESS="$NBA" XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$CFG" \
    XDG_CACHE_HOME="$CACHE" XDG_STATE_HOME="$STATE" WAYLAND_DISPLAY="$SOCK" QML_DISABLE_DISK_CACHE=1 \
    QT_LOGGING_RULES="$rules" QT_MESSAGE_PATTERN="$LOG_PATTERN" KDE_DISABLE_KDEBUGSETUP=1 \
    plasmashell >>"$PLASMA_LOG" 2>&1 </dev/null &
  PLASMA_PID=$!
  CHILD_PIDS+=("$PLASMA_PID")
  sleep 6
}

if [ "$PLASMA" -eq 1 ]; then
  SAY "lanzado plasmashell en el anidado (solo plasmoids de sistema)"
  start_plasmashell
  if [ -n "$WP_PNG" ]; then
    SAY "wallpaper de prueba: esperando el appletsrc de fábrica (etapa 1)..."
    APPLETSRC=""
    for _ in $(seq 1 25); do
      APPLETSRC=$(find "$CFG" -maxdepth 1 -name '*appletsrc*' -type f -print -quit 2>/dev/null)
      [ -n "$APPLETSRC" ] && grep -q '^\[Containments\]\[[0-9]*\]$' "$APPLETSRC" && break
      sleep 1
    done
    # El containment de ESCRITORIO es el bloque [Containments][N] con
    # formfactor=0 (los paneles traen formfactor=2; medido en el host).
    DESKTOP_CID=""
    [ -n "$APPLETSRC" ] && DESKTOP_CID=$(
      awk '
            /^\[Containments\]\[[0-9]+\]$/ {
                id = $0
                sub(/^\[Containments\]\[/, "", id)
                sub(/\]$/, "", id)
                next
            }
            # Any other section header leaves the containment-root block: a
            # formfactor=0 inside some applet config must NOT count.
            /^\[/ { id = "" }
            /^formfactor=0$/ && id != "" { print id
            exit }
            ' "$APPLETSRC"
    )
    if [ -n "$DESKTOP_CID" ]; then
      kill "$PLASMA_PID" 2>/dev/null || true
      for _ in $(seq 1 20); do
        kill -0 "$PLASMA_PID" 2>/dev/null || break
        sleep 0.5
      done
      if kwriteconfig6 --file "$APPLETSRC" --group Containments --group "$DESKTOP_CID" \
        --key wallpaperplugin org.kde.image &&
        kwriteconfig6 --file "$APPLETSRC" --group Containments --group "$DESKTOP_CID" \
          --group Wallpaper --group org.kde.image --group General \
          --key Image "file://$WP_PNG" &&
        [ "$(kreadconfig6 --file "$APPLETSRC" --group Containments --group "$DESKTOP_CID" \
          --group Wallpaper --group org.kde.image --group General --key Image)" = "file://$WP_PNG" ]; then
        SAY "wallpaper de prueba aplicado al containment $DESKTOP_CID de $(basename "$APPLETSRC")"
      else
        SAY "aviso: no pude parchear el appletsrc; queda el wallpaper del sistema"
        WP_STATUS="del sistema (no pude parchear el appletsrc)"
      fi
      SAY "relanzando plasmashell con la config parcheada (etapa 2)..."
      start_plasmashell
    else
      SAY "aviso: plasmashell no dejó un containment de escritorio en el appletsrc; wallpaper del sistema"
      WP_STATUS="del sistema (appletsrc sin containment)"
    fi
  fi
else
  SAY "sin plasmashell en el anidado (--no-plasma): sin panel ni wallpaper de escritorio"
fi

# 6. Ventanas: una por escritorio virtual, para que las 3 caras tengan contenido.
#    Se cambia de escritorio por DBus (setCurrentDesktop) antes de lanzar cada
#    app; así la prueba siempre empieza con las caras llenas. Lista editable con
#    KUBE_NESTED_APPS="konsole dolphin kate".
if [ "$APPS" -eq 1 ]; then
  index=0
  for app in ${KUBE_NESTED_APPS:-konsole dolphin kate}; do
    if ! command -v "$app" >/dev/null 2>&1; then
      SAY "aviso: no encuentro $app; sigo con la siguiente"
      continue
    fi
    desktop=$(((index % DESKTOPS) + 1))
    busctl --address="$NBA" call org.kde.KWin /KWin org.kde.KWin \
      setCurrentDesktop i "$desktop" >/dev/null 2>&1 || true
    DBUS_SESSION_BUS_ADDRESS="$NBA" XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$CFG" \
      XDG_CACHE_HOME="$CACHE" XDG_STATE_HOME="$STATE" WAYLAND_DISPLAY="$SOCK" \
      "$app" >/dev/null 2>&1 </dev/null &
    CHILD_PIDS+=("$!")
    SAY "lanzado $app en el escritorio $desktop"
    sleep 2
    index=$((index + 1))
  done
  # De vuelta al primer escritorio: la prueba empieza siempre igual.
  busctl --address="$NBA" call org.kde.KWin /KWin org.kde.KWin \
    setCurrentDesktop i 1 >/dev/null 2>&1 || true
else
  SAY "sin ventanas en el anidado (--no-apps: las 3 caras salen vacías)"
fi

# The hint is informational only: do not advertise a kill for a pid that is no
# longer a nested kwin_wayland (or never was one).
if is_nested_pid "$NESTED_PID"; then
  STOP_HINT="kill $NESTED_PID"
else
  STOP_HINT="el anidado ya no está vivo (no hay PID que matar)"
fi

cat <<EOF

======================================================================
 KWin anidado LISTO. $DESKTOPS escritorios virtuales = $DESKTOPS caras del cubo (el acuario exige 3 o más).

 >>> LAS PRUEBAS LAS HACES TÚ, DIRECTAMENTE EN LA VENTANA ANIDADA. <<<
     (Este script NO toma capturas de pantalla.)

   1. Dale foco a la ventana del anidado (clic dentro).
   2. Pulsa $NESTED_SHORTCUT para abrir / cerrar el cubo. Meta+C NO vale:
      el compositor del host se queda ese atajo global y dentro del anidado
      nunca llega a KWin. No hay borde de activacion: el puntero virtual vive
      en la esquina superior izquierda y el borde dispararia solo.
   3. Configura el efecto DENTRO del anidado (System Settings), o edita
      $CFG/kwinrc  sección [Effect-kube-effect].
   4. Rota los escritorios/fondos y comprueba lo que quieras.
      Con el wallpaper de prueba: la cuadrícula y el cuadrante magenta deben
      quedar en la esquina superior-IZQUIERDA de cada cara; si el patrón sale
      espejado o girado, esa cara está mapeando la textura al revés.
      La app de cada escritorio debe verse SOLO en la cara de ese escritorio.

   Engranaje del efecto = menú QML (config.ui).
   Wallpaper del anidado: $WP_STATUS

   Comprobar el efecto desde el host (sin adivinar):
     busctl --address="$(cat $ADDR)" call org.kde.KWin /Effects \
       org.kde.kwin.Effects isEffectLoaded s kube-effect
     (si dice "false", el journal del anidado trae el error QML exacto)

   Parar el anidado:   $STOP_HINT
   Raíz del arnés:     $HARNESS_ROOT (config, data y logs)
   Logs:               $KWIN_LOG
                       $PLASMA_LOG
======================================================================
EOF

# 8. Seguir los logs en vivo. Ctrl+C para todo (deja de seguir y para el
#    anidado); con --no-follow se sale dejándolo vivo.
if [ "$FOLLOW" -eq 1 ] && is_nested_pid "$NESTED_PID"; then
  trap 'echo; SAY "Ctrl+C: parando el anidado…"; stop_nested; SAY "anidado parado"; CLEAN_TREE=1; exit 0' INT TERM
  LOGS=("$KWIN_LOG")
  [ -f "$PLASMA_LOG" ] && LOGS+=("$PLASMA_LOG")
  SAY "siguiendo logs en vivo (Ctrl+C para parar el anidado)"
  # Un solo tail: sin tuberías que dejen procesos huérfanos y con una sola
  # señal para cortarlo. Con varios ficheros imprime la cabecera '==> x <=='.
  tail -n +1 -F "${LOGS[@]}" 2>/dev/null &
  TAIL_PID=$!
  while is_nested_pid "$NESTED_PID" && kill -0 "$TAIL_PID" 2>/dev/null; do
    sleep 1
  done
  kill "$TAIL_PID" 2>/dev/null || true
  wait "$TAIL_PID" 2>/dev/null || true
  trap - INT TERM
  if is_nested_pid "$NESTED_PID"; then
    SAY "dejo de seguir los logs; el anidado sigue vivo (kill $NESTED_PID)"
  else
    SAY "el compositor anidado terminó; limpio lo que lanzó el arnés"
    stop_nested
    CLEAN_TREE=1
  fi
elif [ "$FOLLOW" -eq 0 ]; then
  SAY "logs en $KWIN_LOG · $PLASMA_LOG (--no-follow: no los sigo)"
  SAY "el anidado sigue vivo: $HARNESS_ROOT se conserva (se reusa en el próximo arranque)"
fi
