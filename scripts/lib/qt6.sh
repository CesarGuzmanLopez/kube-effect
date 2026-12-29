# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Shared Qt6 tool/import detection for scripts/verify.sh and scripts/qml-cache.sh.
# Both scripts locate the same Qt6 toolchain; keeping the logic here avoids two
# copies drifting apart.

# Qt6 tools/imports: explicit env overrides win; otherwise detect them from
# PATH, qmake6/qtpaths6 and common multi-distro prefixes, never assuming one
# distro path. Qt5 tools may coexist (e.g. /usr/bin/qmllint), so auto-detected
# candidates are version-checked for Qt 6.
qt6_tool_version_ok() { # <bin> <tool-name> (qmllint/qmlformat)
  local bin=$1 tool=$2 out
  [ -x "$bin" ] || return 1
  out=$("$bin" --version 2>/dev/null | head -1) || return 1
  case "$out" in
  *"$tool 6."*) return 0 ;;
  esac
  return 1
}

qt6_tool_in_dir() { # <dir> <tool>: canonical or distro-suffixed Qt6 binary
  local dir=${1%/} tool=$2 cand
  for cand in "$dir/${tool}6" "$dir/${tool}-qt6" "$dir/$tool"; do
    if [ -x "$cand" ]; then
      printf '%s' "$cand"
      return 0
    fi
  done
  return 1
}

qt6_checked_tool_in_dir() { # <dir> <tool>: first candidate that reports Qt 6
  local dir=${1%/} tool=$2 cand
  for cand in "$dir/${tool}6" "$dir/${tool}-qt6" "$dir/$tool"; do
    [ -x "$cand" ] || continue
    if qt6_tool_version_ok "$cand" "$tool"; then
      printf '%s' "$cand"
      return 0
    fi
  done
  return 1
}

qt6_tools_dir_ok() { # <dir>: has qmllint+qmlformat Qt6 and qmltestrunner
  local dir=${1%/}
  [ -d "$dir" ] || return 1
  qt6_checked_tool_in_dir "$dir" qmllint >/dev/null || return 1
  qt6_checked_tool_in_dir "$dir" qmlformat >/dev/null || return 1
  qt6_tool_in_dir "$dir" qmltestrunner >/dev/null || return 1
  return 0
}

detect_qt6_bin() {
  local name bin dir qm qp key ver
  for name in qmllint6 qmllint-qt6 qmllint; do
    bin=$(command -v "$name" 2>/dev/null) || continue
    dir=$(dirname "$bin")
    if qt6_tools_dir_ok "$dir"; then
      printf '%s' "$dir"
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
    for key in QT_INSTALL_BINS QT_INSTALL_LIBEXECS QT_HOST_BINS QT_HOST_LIBEXECS; do
      dir=$("$qm" -query "$key" 2>/dev/null) || continue
      [ -n "$dir" ] || continue
      if qt6_tools_dir_ok "$dir"; then
        printf '%s' "$dir"
        return 0
      fi
    done
  done
  for qp in qtpaths6 qtpaths; do
    command -v "$qp" >/dev/null 2>&1 || continue
    ver=$("$qp" --qt-version 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    for key in QT_INSTALL_BINS QT_INSTALL_LIBEXECS; do
      dir=$("$qp" --query "$key" 2>/dev/null) || continue
      [ -n "$dir" ] || continue
      if qt6_tools_dir_ok "$dir"; then
        printf '%s' "$dir"
        return 0
      fi
    done
  done
  for dir in \
    /usr/lib/qt6/bin /usr/lib/qt6/libexec /usr/lib/qt6 \
    /usr/lib64/qt6/bin /usr/lib64/qt6/libexec /usr/lib64/qt6 \
    /usr/libexec/qt6 /usr/lib/*/qt6/bin /usr/lib/*/qt6/libexec /usr/lib/*/qt6; do
    [ -d "$dir" ] || continue
    if qt6_tools_dir_ok "$dir"; then
      printf '%s' "$dir"
      return 0
    fi
  done
  return 1
}

detect_qml_import() {
  local qm qp dir ver path
  local -a paths=()
  for qm in qmake6 qmake; do
    command -v "$qm" >/dev/null 2>&1 || continue
    ver=$("$qm" -query QT_VERSION 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    dir=$("$qm" -query QT_INSTALL_QML 2>/dev/null) || dir=""
    if [ -n "$dir" ] && [ -d "$dir" ]; then
      printf '%s' "$dir"
      return 0
    fi
  done
  for qp in qtpaths6 qtpaths; do
    command -v "$qp" >/dev/null 2>&1 || continue
    ver=$("$qp" --qt-version 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    dir=$("$qp" --query QT_INSTALL_QML 2>/dev/null) || dir=""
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

# Qt6 qmlcachegen (qml-cache.sh): same discovery order as the verify tools.
detect_qt6_qmlcachegen() {
  local name bin dir qm qp key ver
  for name in qmlcachegen6 qmlcachegen-qt6 qmlcachegen; do
    bin=$(command -v "$name" 2>/dev/null) || continue
    if qt6_tool_version_ok "$bin" qmlcachegen; then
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
      if bin=$(qt6_checked_tool_in_dir "$dir" qmlcachegen); then
        printf '%s' "$bin"
        return 0
      fi
    done
  done
  for qp in qtpaths6 qtpaths; do
    command -v "$qp" >/dev/null 2>&1 || continue
    ver=$("$qp" --qt-version 2>/dev/null) || ver=""
    case "$ver" in
    6.*) ;;
    *) continue ;;
    esac
    for key in QT_INSTALL_LIBEXECS QT_INSTALL_BINS; do
      dir=$("$qp" --query "$key" 2>/dev/null) || continue
      [ -n "$dir" ] || continue
      if bin=$(qt6_checked_tool_in_dir "$dir" qmlcachegen); then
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
    if bin=$(qt6_checked_tool_in_dir "$dir" qmlcachegen); then
      printf '%s' "$bin"
      return 0
    fi
  done
  return 1
}

verify_setup_qt6() {
  if [ -n "${QT6_BIN:-}" ]; then
    :
  else
    QT6_BIN=$(detect_qt6_bin) || QT6_BIN=""
  fi
  if [ -z "$QT6_BIN" ]; then
    printf 'FALLO: no se encontró Qt6 (qmllint/qmlformat/qmltestrunner); define QT6_BIN=/ruta/a/bin\n' >&2
    exit 1
  fi
  if [ -n "${QML_IMPORT:-}" ]; then
    :
  else
    QML_IMPORT=$(detect_qml_import) || QML_IMPORT=""
  fi
  if [ -z "$QML_IMPORT" ]; then
    printf 'FALLO: no se encontró el directorio de imports QML de Qt6; define QML_IMPORT=/ruta/a/qml\n' >&2
    exit 1
  fi
  QMLLINT=$(qt6_checked_tool_in_dir "$QT6_BIN" qmllint) || QMLLINT="$QT6_BIN/qmllint"
  QMLFORMAT=$(qt6_checked_tool_in_dir "$QT6_BIN" qmlformat) || QMLFORMAT="$QT6_BIN/qmlformat"
  QMLTESTRUNNER=$(qt6_tool_in_dir "$QT6_BIN" qmltestrunner) || QMLTESTRUNNER="$QT6_BIN/qmltestrunner"
  for tool in "$QMLLINT" "$QMLFORMAT" "$QMLTESTRUNNER"; do
    if [ ! -x "$tool" ]; then
      printf 'FALLO: no existe la herramienta Qt6: %s\n' "$tool" >&2
      exit 1
    fi
  done
}
