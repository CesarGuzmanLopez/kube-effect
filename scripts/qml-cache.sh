#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Precompile the installed effect's QML/JS into the local Qt disk-cache form
# (.qmlc/.jsc) next to the installed sources with the host's Qt6
# qmlcachegen. Nothing is shipped compiled: the units are generated on this
# machine for its exact Qt version and source tree, so the package stays
# portable across distributions.
#
# Every generated unit is stamped with the MD5 of its source and the
# content-hash validation marker (sourceTimeStamp = -1): the QML engine only
# uses the unit when the source still matches and falls back to the source
# after an update or on a different Qt bytecode version.
#
# Usage: scripts/qml-cache.sh [--clean] [--dry-run] <ui-dir>
#   --clean    remove existing .qmlc/.jsc/.mjsc/.aotstats before compiling
#   --dry-run  print what would be done; change nothing
# Env: QMLCACHEGEN=/path/to/qmlcachegen  (override detection)
#      QML_IMPORT=/path/to/qml          (override the QML import directory)
#      KUBE_NO_CACHE=1                  (skip entirely)
# Exit: 0 ok/skipped, 1 one or more files failed, 2 usage/IO error.

set -uo pipefail

note() { printf 'qml-cache: %s\n' "$*"; }
warn() { printf 'qml-cache: warning: %s\n' "$*" >&2; }

usage() {
  printf 'usage: %s [--clean] [--dry-run] <ui-dir>\n' "$0"
}

clean=0
dry_run=0
ui_dir=""
while [ "$#" -gt 0 ]; do
  case $1 in
  --clean) clean=1 ;;
  --dry-run) dry_run=1 ;;
  -h | --help)
    usage
    exit 0
    ;;
  -*)
    warn "unknown option: $1"
    usage >&2
    exit 2
    ;;
  *)
    if [ -n "$ui_dir" ]; then
      warn "only one ui-dir is accepted"
      usage >&2
      exit 2
    fi
    ui_dir=$1
    ;;
  esac
  shift
done
if [ -z "$ui_dir" ]; then
  usage >&2
  exit 2
fi
if [ ! -d "$ui_dir" ]; then
  warn "not a directory: $ui_dir"
  exit 2
fi
if [ "${KUBE_NO_CACHE:-0}" = "1" ] || [ "${QMLCACHEGEN:-}" = "off" ] || [ "${QMLCACHEGEN:-}" = "none" ]; then
  note "skipped (disabled)"
  exit 0
fi

is_qt6_cachegen() {
  local bin=$1 out
  [ -n "$bin" ] && [ -x "$bin" ] || return 1
  out=$("$bin" --version 2>/dev/null | head -1) || return 1
  case "$out" in
  "qmlcachegen 6."*) return 0 ;;
  esac
  return 1
}

qtpaths_qt6() { # <qtpaths cmd>: true when it reports a Qt 6 version
  local tool=$1 ver
  ver=$("$tool" --qt-version 2>/dev/null) || return 1
  case "$ver" in
  6.*) return 0 ;;
  esac
  return 1
}

cachegen_in_dir() { # <dir>: canonical or distro-suffixed Qt6 qmlcachegen
  local dir=${1%/} name bin
  for name in qmlcachegen6 qmlcachegen-qt6 qmlcachegen; do
    bin="$dir/$name"
    if is_qt6_cachegen "$bin"; then
      printf '%s' "$bin"
      return 0
    fi
  done
  return 1
}

find_qmlcachegen() {
  local bin dir name qm qp key ver
  if [ -n "${QMLCACHEGEN:-}" ] && is_qt6_cachegen "$QMLCACHEGEN"; then
    printf '%s' "$QMLCACHEGEN"
    return 0
  fi
  for name in qmlcachegen6 qmlcachegen-qt6 qmlcachegen; do
    bin=$(command -v "$name" 2>/dev/null) || continue
    if is_qt6_cachegen "$bin"; then
      printf '%s' "$bin"
      return 0
    fi
  done
  for qm in qmake6 qmake; do
    command -v "$qm" >/dev/null 2>&1 || continue
    ver=$("$qm" -query QT_VERSION 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    for key in QT_HOST_LIBEXECS QT_INSTALL_LIBEXECS QT_HOST_BINS QT_INSTALL_BINS; do
      dir=$("$qm" -query "$key" 2>/dev/null) || continue
      [ -n "$dir" ] || continue
      if bin=$(cachegen_in_dir "$dir"); then
        printf '%s' "$bin"
        return 0
      fi
    done
  done
  for qp in qtpaths6 qtpaths; do
    command -v "$qp" >/dev/null 2>&1 || continue
    qtpaths_qt6 "$qp" || continue
    for key in QT_INSTALL_LIBEXECS QT_INSTALL_BINS; do
      dir=$("$qp" --query "$key" 2>/dev/null) || continue
      [ -n "$dir" ] || continue
      if bin=$(cachegen_in_dir "$dir"); then
        printf '%s' "$bin"
        return 0
      fi
    done
  done
  for dir in \
    /usr/lib/qt6 /usr/lib/qt6/bin /usr/lib/qt6/libexec \
    /usr/lib64/qt6 /usr/lib64/qt6/bin /usr/lib64/qt6/libexec \
    /usr/libexec/qt6 \
    /usr/lib/*/qt6 /usr/lib/*/qt6/bin /usr/lib/*/qt6/libexec; do
    [ -d "$dir" ] || continue
    if bin=$(cachegen_in_dir "$dir"); then
      printf '%s' "$bin"
      return 0
    fi
  done
  return 1
}

find_qml_import() {
  local dir qm qp ver path
  local -a paths=()
  if [ -n "${QML_IMPORT:-}" ] && [ -d "$QML_IMPORT" ]; then
    printf '%s' "$QML_IMPORT"
    return 0
  fi
  for qm in qmake6 qmake; do
    command -v "$qm" >/dev/null 2>&1 || continue
    ver=$("$qm" -query QT_VERSION 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    dir=$("$qm" -query QT_INSTALL_QML 2>/dev/null) || continue
    if [ -n "$dir" ] && [ -d "$dir" ]; then
      printf '%s' "$dir"
      return 0
    fi
  done
  for qp in qtpaths6 qtpaths; do
    command -v "$qp" >/dev/null 2>&1 || continue
    qtpaths_qt6 "$qp" || continue
    dir=$("$qp" --query QT_INSTALL_QML 2>/dev/null) || continue
    if [ -n "$dir" ] && [ -d "$dir" ]; then
      printf '%s' "$dir"
      return 0
    fi
  done
  if [ -n "${QML_IMPORT_PATH:-}" ]; then
    IFS=: read -r -a paths <<<"$QML_IMPORT_PATH"
    for path in ${paths[@]+"${paths[@]}"}; do
      if [ -d "$path/QtQuick" ]; then
        printf '%s' "$path"
        return 0
      fi
    done
    for path in ${paths[@]+"${paths[@]}"}; do
      if [ -d "$path" ]; then
        printf '%s' "$path"
        return 0
      fi
    done
  fi
  for dir in \
    /usr/lib/qt6/qml /usr/lib/qt6 \
    /usr/lib64/qt6/qml /usr/lib64/qt6 \
    /usr/libexec/qt6/qml /usr/libexec/qt6 \
    /usr/lib/*/qt6/qml /usr/lib/*/qt6; do
    [ -d "$dir/QtQuick" ] || continue
    printf '%s' "$dir"
    return 0
  done
  return 1
}

cachegen=$(find_qmlcachegen) || cachegen=""
if [ -z "$cachegen" ]; then
  if [ "$dry_run" -eq 1 ]; then
    note "would precompile QML/JS in $ui_dir (qmlcachegen Qt6 not found now)"
    exit 0
  fi
  note "qmlcachegen (Qt 6) not found; KWin will compile and cache QML at runtime"
  exit 0
fi
qml_import=$(find_qml_import) || qml_import=""
stub_dir=""
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd) || script_dir=""
if [ -n "$script_dir" ] && [ -d "$script_dir/../tools/kwin-stub" ]; then
  stub_dir=$(cd "$script_dir/../tools/kwin-stub" && pwd)
fi

cd "$ui_dir" || exit 2
total=0
while IFS= read -r -d '' f; do total=$((total + 1)); done < <(find . -type f \( -name '*.qml' -o -name '*.js' -o -name '*.mjs' \) -print0)

if [ "$dry_run" -eq 1 ]; then
  if [ "$clean" -eq 1 ]; then
    note "would remove existing .qmlc/.jsc/.mjsc/.aotstats under $ui_dir"
  fi
  note "would compile $total files with $cachegen into $ui_dir"
  exit 0
fi

if [ "$clean" -eq 1 ]; then
  find . -type f \( -name '*.qmlc' -o -name '*.jsc' -o -name '*.mjsc' -o -name '*.aotstats' \) -delete
fi

errlog=$(mktemp "${TMPDIR:-/tmp}/kube-qmlcache.XXXXXX") || exit 2
trap 'rm -f "$errlog"' EXIT

stamp_unit() {
  local src=$1 unit=$2 magic hex esc
  magic=$(head -c 8 -- "$unit" 2>/dev/null) || return 1
  [ "$magic" = "qv4cdata" ] || return 1
  hex=$(md5sum -- "$src" | awk '{print $1}') || return 1
  [ "${#hex}" -eq 32 ] || return 1
  esc=$(printf '%s' "$hex" | sed 's/../\\x&/g') || return 1
  printf '%b' "$esc" | dd of="$unit" bs=1 seek=28 count=16 conv=notrunc 2>/dev/null || return 1
  printf '\377\377\377\377\377\377\377\377' | dd of="$unit" bs=1 seek=16 count=8 conv=notrunc 2>/dev/null || return 1
  return 0
}

ok=0
fail=0
while IFS= read -r -d '' f; do
  rel=${f#./}
  unit="${f}c"
  cmd=("$cachegen" --only-bytecode)
  [ -n "$qml_import" ] && cmd+=(-I "$qml_import")
  [ -n "$stub_dir" ] && cmd+=(-I "$stub_dir")
  cmd+=(--resource-path "/$rel" "$rel")
  if ! "${cmd[@]}" >/dev/null 2>"$errlog"; then
    warn "failed: $rel ($(head -1 "$errlog"))"
    rm -f -- "$unit" "${unit}.aotstats"
    fail=$((fail + 1))
    continue
  fi
  if [ ! -f "$unit" ]; then
    warn "no cache output for: $rel"
    fail=$((fail + 1))
    continue
  fi
  rm -f -- "${unit}.aotstats"
  if stamp_unit "$rel" "$unit"; then
    ok=$((ok + 1))
  else
    warn "could not stamp: $rel"
    rm -f -- "$unit"
    fail=$((fail + 1))
  fi
done < <(find . -type f \( -name '*.qml' -o -name '*.js' -o -name '*.mjs' \) -print0 | sort -z)

note "compiled $ok/$total files with $cachegen"
if [ "$fail" -gt 0 ]; then
  warn "$fail file(s) failed; their sources stay active without cache"
  exit 1
fi
exit 0
