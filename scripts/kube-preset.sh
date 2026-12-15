#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
#
# kube-preset - presets de usuario de Kube Effect.
#
# Un preset de usuario es un JSON con las ocho claves núcleo que el efecto
# resuelve antes que el preset de fábrica (Shape, CubeFaceDisplacement,
# DistanceFactor, CapTop, CapBottom, Background, InteriorSource, Floor), en
# valores numéricos o booleanos (los enums como índice de kwinrc), y
# opcionalmente cualquier subconjunto de claves extendidas (Transition,
# Fisheye, BackgroundSpin, DesktopLabels, DesktopLabelPosition,
# DesktopLabelSize, DesktopLabelOpacity, UnfoldOnOpen, SnowOverlay,
# SnowOverlayAmount, ReflectHull, WindowWobble, WindowDragMove, WallMode,
# DragInertia, WheelRotate, MultiScreen). Los archivos antiguos de solo ocho
# claves siguen siendo válidos. Vive en
#   ${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/<nombre>.json
# El efecto lo lee cada vez que se abre (necesita QML_XHR_ALLOW_FILE_READ=1 en
# el entorno de la sesión, igual que los modelos .glb del usuario).
set -u

PROG=${0##*/}
SCRIPT_DIR=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd) || exit 1
LIB_DIR="$SCRIPT_DIR/lib"
CONFIG=${KUBE_EFFECT_CONFIG:-"$SCRIPT_DIR/../package/contents/config/main.xml"}
PRESET_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/effects/kube-effect/presets"
GROUP=Effect-kube-effect
ENTRY=PresetName

# main.xml is the single source of the keys: their KConfigXT type and
# default. The eight core keys are required; the extended keys are optional
# and may appear as any subset in a file. Python only parses XML/JSON and
# coerces; the KDE tools do the I/O.
helper() {
  python3 "$LIB_DIR/kube-preset-helper.py" "$CONFIG" "$@"
}

usage() {
  printf '%s\n' \
    "Uso: $PROG <comando> [nombre]" \
    "" \
    "Presets de usuario de Kube Effect: un JSON con las ocho claves de overlay" \
    "(Shape, CubeFaceDisplacement, DistanceFactor, CapTop, CapBottom," \
    "Background, InteriorSource, Floor) y opcionalmente claves extendidas" \
    "(Transition, Fisheye, BackgroundSpin, DesktopLabels," \
    "DesktopLabelPosition, DesktopLabelSize, DesktopLabelOpacity," \
    "UnfoldOnOpen, SnowOverlay, SnowOverlayAmount, ReflectHull, WindowWobble," \
    "WindowDragMove, WallMode, DragInertia, WheelRotate, MultiScreen) en la" \
    "carpeta:" \
    "  $PRESET_DIR" \
    "" \
    "Comandos:" \
    "  list              Presets de usuario y de fábrica" \
    "  show <nombre>     Imprime el JSON del preset" \
    "  save <nombre>     Guarda los ajustes actuales de kwinrc (claves núcleo y extendidas) como preset" \
    "  load <nombre>     Escribe el preset en kwinrc y lo activa (PresetName)" \
    "  delete <nombre>   Borra el archivo y limpia PresetName si apuntaba a él" \
    "" \
    "Nombre: letras, números, espacio, '-' y '_' (sin puntos ni rutas)." \
    "Opciones: -h, --help"
}

die() {
  printf '%s: %s\n' "$PROG" "$*" >&2
  exit 1
}

# File names only: no path separators, no dots (so no ".."), no hidden files,
# no leading/trailing spaces. C.UTF-8 lets accented letters through.
valid_name() {
  (
    LC_ALL=C.UTF-8
    re='^[[:alpha:][:digit:]_][[:alpha:][:digit:] _-]*$'
    [[ $1 =~ $re ]] && [[ $1 != *" " ]]
  )
}

require_name() {
  [ "$#" -ge 1 ] && [ -n "$1" ] || die "falta el nombre del preset (usa: $PROG --help)"
  [ "${#1}" -le 64 ] || die "nombre demasiado largo (máximo 64 caracteres)"
  valid_name "$1" || die "nombre inválido '$1': solo letras, números, espacio, '-' y '_' (sin puntos ni rutas)"
}

preset_file() {
  printf '%s/%s.json' "$PRESET_DIR" "$1"
}

cmd_list() {
  command -v python3 >/dev/null 2>&1 || die "falta python3"
  local factory
  if ! factory=$(helper factory); then
    die "no se pudieron leer los presets de fábrica de $CONFIG"
  fi
  printf 'Presets de fábrica:\n'
  printf '%s\n' "$factory" | sed 's/^/  /'
  printf 'Presets de usuario (%s):\n' "$PRESET_DIR"
  local found=0 file
  if [ -d "$PRESET_DIR" ]; then
    while IFS= read -r file; do
      found=1
      printf '  %s\n' "${file%.json}"
    done < <(find "$PRESET_DIR" -maxdepth 1 -type f -name '*.json' -printf '%f\n' | sort)
  fi
  [ "$found" -eq 1 ] || printf '  (ninguno)\n'
}

cmd_show() {
  require_name "${1-}"
  local file
  file=$(preset_file "$1")
  [ -f "$file" ] || die "no existe el preset de usuario '$1' ($file)"
  sed -n '1,$p' "$file"
}

cmd_save() {
  require_name "${1-}"
  command -v python3 >/dev/null 2>&1 || die "falta python3"
  command -v kreadconfig6 >/dev/null 2>&1 || die "falta kreadconfig6 (paquete kconfig de KDE)"
  mkdir -p -- "$PRESET_DIR" || die "no se pudo crear $PRESET_DIR"

  local file rawfile jsonfile entries key kind default raw lines=""
  file=$(preset_file "$1")
  rawfile=$(mktemp "${TMPDIR:-/tmp}/kube-preset.XXXXXX") || die "no se pudo crear un temporal"
  jsonfile=$(mktemp "$PRESET_DIR/.$1.XXXXXX") || {
    rm -f -- "$rawfile"
    die "no se pudo crear el temporal del preset"
  }

  if ! entries=$(helper defaults); then
    rm -f -- "$rawfile" "$jsonfile"
    die "no se pudieron leer los tipos y defaults de $CONFIG"
  fi
  while IFS=$'\t' read -r key kind default; do
    [ -n "$key" ] || continue
    raw=$(kreadconfig6 --file kwinrc --group "$GROUP" --key "$key" --default "$default" 2>/dev/null)
    [ -n "$raw" ] || raw=$default
    lines+="$key=$raw"$'\n'
  done <<<"$entries"

  printf '%s' "$lines" >"$rawfile" || {
    rm -f -- "$rawfile" "$jsonfile"
    die "no se pudo preparar el JSON"
  }
  if ! helper write "$rawfile" >"$jsonfile"; then
    rm -f -- "$rawfile" "$jsonfile"
    die "no se pudo generar el JSON del preset"
  fi
  rm -f -- "$rawfile"
  mv -f -- "$jsonfile" "$file" || {
    rm -f -- "$jsonfile"
    die "no se pudo escribir $file"
  }
  printf 'Preset de usuario guardado: %s\n' "$file"
}

cmd_load() {
  require_name "${1-}"
  command -v python3 >/dev/null 2>&1 || die "falta python3"
  command -v kwriteconfig6 >/dev/null 2>&1 || die "falta kwriteconfig6 (paquete kconfig de KDE)"
  local file rows key kind value
  file=$(preset_file "$1")
  [ -f "$file" ] || die "no existe el preset de usuario '$1' ($file)"
  if ! rows=$(helper validate "$file"); then
    die "el preset '$1' no es válido; kwinrc no se ha tocado"
  fi

  while IFS=$'\t' read -r key kind value; do
    [ -n "$key" ] || continue
    if [ "$kind" = bool ]; then
      kwriteconfig6 --file kwinrc --group "$GROUP" --key "$key" --type bool "$value" ||
        die "kwriteconfig6 falló al escribir $key"
    else
      kwriteconfig6 --file kwinrc --group "$GROUP" --key "$key" "$value" ||
        die "kwriteconfig6 falló al escribir $key"
    fi
  done <<<"$rows"
  kwriteconfig6 --file kwinrc --group "$GROUP" --key "$ENTRY" --type string "$1" ||
    die "kwriteconfig6 falló al activar $ENTRY"

  printf 'Preset activo: %s\n' "$1"
  printf 'Aplícalo en KWin con: qdbus6 org.kde.KWin /KWin reconfigure\n'
  printf '(el JSON se relee en cada apertura del efecto; no hay que reiniciar KWin)\n'
}

cmd_delete() {
  require_name "${1-}"
  local file current
  file=$(preset_file "$1")
  [ -f "$file" ] || die "no existe el preset de usuario '$1' ($file)"
  rm -f -- "$file" || die "no se pudo borrar $file"
  printf 'Preset de usuario borrado: %s\n' "$file"
  if command -v kreadconfig6 >/dev/null 2>&1 && command -v kwriteconfig6 >/dev/null 2>&1; then
    current=$(kreadconfig6 --file kwinrc --group "$GROUP" --key "$ENTRY" 2>/dev/null)
    if [ "$current" = "$1" ]; then
      kwriteconfig6 --file kwinrc --group "$GROUP" --key "$ENTRY" --delete ||
        die "no se pudo limpiar $ENTRY en kwinrc"
      printf '%s limpiado en kwinrc. Aplícalo con: qdbus6 org.kde.KWin /KWin reconfigure\n' "$ENTRY"
    fi
  fi
}

[ "$#" -ge 1 ] || {
  usage >&2
  exit 1
}

case $1 in
list)
  cmd_list
  ;;
show)
  shift
  cmd_show "$@"
  ;;
save)
  shift
  cmd_save "$@"
  ;;
load)
  shift
  cmd_load "$@"
  ;;
delete)
  shift
  cmd_delete "$@"
  ;;
-h | --help)
  usage
  ;;
*)
  printf '%s: comando desconocido: %s\n' "$PROG" "$1" >&2
  usage >&2
  exit 1
  ;;
esac
