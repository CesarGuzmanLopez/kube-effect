#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
#
# kube-preset - presets de usuario de Kube Effect.
#
# Un preset de usuario es un JSON con las ocho claves que el efecto resuelve
# antes que el preset de fábrica (Shape, CubeFaceDisplacement, DistanceFactor,
# CapTop, CapBottom, Background, InteriorSource, Floor), en valores numéricos
# o booleanos (los enums como índice de kwinrc). Vive en
#   ${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/<nombre>.json
# El efecto lo lee cada vez que se abre (necesita QML_XHR_ALLOW_FILE_READ=1 en
# el entorno de la sesión, igual que los modelos .glb del usuario).
set -u

PROG=${0##*/}
SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd) || exit 1
CONFIG=${KUBE_EFFECT_CONFIG:-"$SCRIPT_DIR/../package/contents/config/main.xml"}
PRESET_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/effects/kube-effect/presets"
GROUP=Effect-kube-effect
ENTRY=PresetName

# main.xml is the single source of the eight keys: their KConfigXT type and
# default. Python only parses XML/JSON and coerces; the KDE tools do the I/O.
helper() {
  python3 - "$CONFIG" "$@" <<'PY'
import json
import sys
import xml.etree.ElementTree as ET

NS = "{http://www.kde.org/standards/kcfg/1.0}"
KEYS = ["Shape", "CubeFaceDisplacement", "DistanceFactor", "CapTop", "CapBottom", "Background", "InteriorSource", "Floor"]
INT_TYPES = ("Enum", "Int")


def fail(message):
    print("kube-preset: " + message, file=sys.stderr)
    raise SystemExit(1)


def read_entries(config):
    try:
        root = ET.parse(config).getroot()
    except OSError as error:
        fail("no se pudo leer " + config + ": " + str(error))
    found = {}
    for node in root.iter(NS + "entry"):
        name = node.get("name")
        if name in KEYS:
            found[name] = {
                "type": node.get("type"),
                "choices": [choice.get("name") for choice in node.iter(NS + "choice")],
                "default": (node.findtext(NS + "default") or "").strip(),
            }
    missing = [key for key in KEYS if key not in found]
    if missing:
        fail(config + ": faltan las claves " + ", ".join(missing))
    return found


def default_value(info, key):
    kind = info["type"]
    if kind == "Enum":
        if info["default"] not in info["choices"]:
            fail("main.xml " + key + ": default '" + info["default"] + "' no es una opción")
        return info["choices"].index(info["default"])
    if kind == "Bool":
        return info["default"].lower() == "true"
    try:
        return int(float(info["default"])) if kind == "Int" else float(info["default"])
    except ValueError:
        fail("main.xml " + key + ": default no numérico")


def default_text(info, key):
    value = default_value(info, key)
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def coerce(info, raw):
    kind = info["type"]
    text = str(raw).strip()
    if kind == "Bool":
        lowered = text.lower()
        if lowered in ("true", "1"):
            return True
        if lowered in ("false", "0"):
            return False
        return None
    try:
        number = float(text)
    except ValueError:
        return None
    if kind in INT_TYPES:
        return int(number) if number.is_integer() else None
    return number


def mode_defaults(config):
    entries = read_entries(config)
    for key in KEYS:
        info = entries[key]
        print(key + "\t" + info["type"] + "\t" + default_text(info, key))


def mode_write(config, path):
    entries = read_entries(config)
    values = {}
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            line = line.rstrip("\n")
            if "=" not in line:
                continue
            key, raw = line.split("=", 1)
            if key not in entries:
                continue
            value = coerce(entries[key], raw)
            if value is not None:
                values[key] = value
    # Every key ships: an incomplete file would silently leave layer holes.
    ordered = {key: values.get(key, default_value(entries[key], key)) for key in KEYS}
    json.dump(ordered, sys.stdout, indent=2, ensure_ascii=False)
    sys.stdout.write("\n")


def mode_validate(config, path):
    entries = read_entries(config)
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except OSError as error:
        fail("no se pudo leer " + path + ": " + str(error))
    except ValueError as error:
        fail(path + ": JSON inválido (" + str(error) + ")")
    if not isinstance(data, dict):
        fail(path + ": el JSON debe ser un objeto")
    missing = [key for key in KEYS if key not in data]
    if missing:
        fail(path + ": faltan las claves " + ", ".join(missing))
    for key in KEYS:
        value = coerce(entries[key], data[key])
        if value is None:
            fail(path + ": valor inválido en " + key)
        if entries[key]["type"] == "Bool":
            print(key + "\tbool\t" + ("true" if value else "false"))
        elif entries[key]["type"] in INT_TYPES:
            print(key + "\tint\t" + str(value))
        else:
            print(key + "\tdouble\t" + str(value))


def mode_factory(config):
    try:
        root = ET.parse(config).getroot()
    except OSError as error:
        fail("no se pudo leer " + config + ": " + str(error))
    for node in root.iter(NS + "entry"):
        if node.get("name") == "Preset":
            for choice in node.iter(NS + "choice"):
                print(choice.get("name"))
            return
    fail(config + ": falta la entrada Preset")


def main(argv):
    if len(argv) < 3:
        fail("uso interno inválido")
    config, mode = argv[1], argv[2]
    if mode == "defaults":
        mode_defaults(config)
    elif mode == "write" and len(argv) == 4:
        mode_write(config, argv[3])
    elif mode == "validate" and len(argv) == 4:
        mode_validate(config, argv[3])
    elif mode == "factory":
        mode_factory(config)
    else:
        fail("uso interno inválido")


main(sys.argv)
PY
}

usage() {
  printf '%s\n' \
    "Uso: $PROG <comando> [nombre]" \
    "" \
    "Presets de usuario de Kube Effect: un JSON con las ocho claves de overlay" \
    "(Shape, CubeFaceDisplacement, DistanceFactor, CapTop, CapBottom," \
    "Background, InteriorSource, Floor) en la carpeta:" \
    "  $PRESET_DIR" \
    "" \
    "Comandos:" \
    "  list              Presets de usuario y de fábrica" \
    "  show <nombre>     Imprime el JSON del preset" \
    "  save <nombre>     Guarda los ajustes actuales de kwinrc como preset" \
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
