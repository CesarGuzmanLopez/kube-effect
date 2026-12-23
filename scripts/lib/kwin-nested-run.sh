# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Launch/session flow for kwin-nested-test.sh.

nested_launch_compositor() {
  # 4. Arrancar el KWin anidado en una ventana 1600x900, bus privado. SOLO
  #    Wayland: sin --xwayland. El proyecto no apunta a X11, y levantar un Xwayland
  #    dentro del anidado abre un bloqueo mutuo con el sondeo HW de ffmpeg (ver el
  #    export QT_FFMPEG_DECODING_HW_DEVICE_TYPES de arriba).
  #    Logs completos del compositor: Qt calla por defecto las categorías debug/
  #    info (qt.qml.*, KWin.*), así que se fuerzan y el patrón añade tiempo, tipo
  #    y categoría a cada línea; sin ellos un console.warn o un binding loop
  #    quedan ilegibles. KUBE_NESTED_LOG_RULES sustituye la regla; siempre se
  #    apagan el sondeo de portales/systemd (el bus privado no responde nunca) y
  #    qt.sql (spam del reloj de Plasma).
  # OJO: "*=true" NO. Enciende también qt.qml.* (resolución de tipos, bindings)
  # e imágenes: medido >3.000 líneas/s que bloquean el compositor anidado y
  # entierran el error que se busca. El console.warn del efecto no necesita
  # reglas (siempre sale), así que solo se encienden las categorías de KWin.
  LOG_RULES="${KUBE_NESTED_LOG_RULES:-kwin*=true;qt.qpa.services=false;qt.core.settings=false;qt.sql*=false}"
  # QML disk cache: disabled by default so each nested run compiles QML from
  # source; KUBE_NESTED_QML_CACHE=0 enables it to reproduce cache bugs.
  QML_DISABLE_DISK_CACHE="${KUBE_NESTED_QML_CACHE:-1}"
  export QML_DISABLE_DISK_CACHE
  # QML_IMPORT_TRACE=1 vuelca miles de líneas de resolución de tipos en cada
  # carga y falsea el tiempo de arranque: opt-in con KUBE_NESTED_IMPORT_TRACE=1,
  # nunca de fábrica.
  LOG_PATTERN='[%{time process} %{type} %{category}@%{file}:%{line}] %{message}'
  # WAYLAND_DEBUG=1 vuelca cada pedido/evento del protocolo (millares de lineas
  # por segundo): solo a demanda, no de fabrica.
  [ -n "${KUBE_NESTED_WAYLAND_DEBUG:-}" ] && export WAYLAND_DEBUG=1
  # Qt gates local-file XMLHttpRequest reads behind QML_XHR_ALLOW_FILE_READ; the
  # in-effect glTF animation player needs it for the user's .glb. Scoped to the
  # nested compositor. It goes in the environment list, not as a bare ${var:+...}:
  # an empty expansion leaves a word and bash reads the next VAR= as the command
  # ("orden no encontrada").
  if [ -n "${KUBE_NESTED_IMPORT_TRACE:-}" ]; then
    SAY "QML_IMPORT_TRACE activado: traza de imports en el log (mucho ruido)"
    export QML_IMPORT_TRACE=1
  fi
  # The nested compositor is a Wayland client of the host session: use its
  # WAYLAND_DISPLAY or discover the first wayland-* socket in the runtime dir.
  if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    for sock in "$RUNTIME_DIR"/wayland-*; do
      [ -S "$sock" ] || continue
      WAYLAND_DISPLAY=${sock##*/}
      break
    done
  fi
  if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    SAY "error: WAYLAND_DISPLAY no está definido y no hay sockets wayland-* en $RUNTIME_DIR"
    exit 1
  fi
  export WAYLAND_DISPLAY
  SAY "arrancando KWin anidado (ventana ${NESTED_WIDTH}x${NESTED_HEIGHT}, solo Wayland, logs completos)..."
  XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$CFG" XDG_CACHE_HOME="$CACHE" XDG_STATE_HOME="$STATE" \
    QML_DISABLE_DISK_CACHE="$QML_DISABLE_DISK_CACHE" \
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
  # From here on the pidfile carries the compositor pid: $! is only
  # dbus-run-session, so cleanup targets the compositor pid.
  NESTED_PID=$(cat "$PIDFILE" 2>/dev/null || true)
  SAY "nested pid=$NESTED_PID bus=$NBA socket=$SOCK"
}

effect_loaded() {
  [ "$(busctl --address="$NBA" call org.kde.KWin /Effects org.kde.kwin.Effects \
    isEffectLoaded s kube-effect 2>/dev/null | awk '{print $2}')" = "true" ]
}

nested_verify_effect_loaded() {
  # 4b. El efecto TIENE que cargar: KWin se queda con un main.qml que falló, el
  #     anidado pinta negro y no avisa de nada ("está trabado, no muestra nada").
  #     Se consulta isEffectLoaded y, si no carga, se imprime el error REAL del
  #     compositor anidado (su journal, filtrado por pid) para no adivinar.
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
}

start_plasmashell() {
  # Ruido ajeno al cubo, silenciado solo en el shell del anidado: Qt avisa
  # "Final member StackingOrder is overridden in class QQmlDMAbstractItemModelData"
  # cada vez que un applet de Plasma monta un delegate sobre el WindowModel de
  # KWin. Viene de plasma-workspace/Qt y no se arregla desde aquí; taparlo deja
  # legible lo que sí importa (las líneas kube-effect:). Si el usuario trae sus
  # propias QT_LOGGING_RULES se conservan detrás.
  local rules="qt.qml.propertyCache.append=false${QT_LOGGING_RULES:+;$QT_LOGGING_RULES}"
  DBUS_SESSION_BUS_ADDRESS="$NBA" XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$CFG" \
    XDG_CACHE_HOME="$CACHE" XDG_STATE_HOME="$STATE" WAYLAND_DISPLAY="$SOCK" QML_DISABLE_DISK_CACHE="${QML_DISABLE_DISK_CACHE:-1}" \
    QT_LOGGING_RULES="$rules" QT_MESSAGE_PATTERN="$LOG_PATTERN" KDE_DISABLE_KDEBUGSETUP=1 \
    plasmashell >>"$PLASMA_LOG" 2>&1 </dev/null &
  PLASMA_PID=$!
  CHILD_PIDS+=("$PLASMA_PID")
  sleep 6
}

nested_start_plasmashell() {
  # 5. plasmashell dentro del anidado: panel y wallpaper. Con XDG_DATA_HOME
  #    temporal no se carga ningún plasmoid descargado: solo los de /usr/share.
  #    Para quitarlo: --no-plasma.
  #    Con wallpaper de prueba el arranque va en dos etapas: (1) plasmashell
  #    arranca con config limpia y escribe su appletsrc de fábrica en $CFG (así no
  #    hay que adivinar el id del containment ni el vínculo con la
  #    actividad/pantalla); (2) se para, se le pone el PNG al containment del
  #    escritorio ([Containments][N] wallpaperplugin=org.kde.image e
  #    [Containments][N][Wallpaper][org.kde.image][General] Image=file://...), y
  #    se relanza leyendo esa config.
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
}

nested_launch_apps() {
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
}

nested_print_summary() {
  # Only advertise a kill for a pid that still is a nested kwin_wayland.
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
   2. Pulsa $NESTED_SHORTCUT para abrir / cerrar el cubo. Meta+C NO vale: el
      compositor del host se queda ese atajo global y dentro del anidado nunca
      llega a KWin.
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
}

nested_follow_logs() {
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
}
