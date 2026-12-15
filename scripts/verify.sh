#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# kube-effect - batería de verificación del paquete store-only.
# Uso: scripts/verify.sh [--fix] (--fix aplica qmlformat en vez de solo comprobar)
set -u
# Keep Python subprocesses from writing __pycache__ (reuse lint scans the tree).
export PYTHONDONTWRITEBYTECODE=1
SCRIPT_DIR=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd) || exit 1
ROOT_DIR=$(cd -- "$SCRIPT_DIR/.." && pwd) || exit 1
cd "$ROOT_DIR" || exit 1
LIB_DIR="$SCRIPT_DIR/lib"

. "$LIB_DIR/verify-qt6.sh" || exit 1
. "$LIB_DIR/verify-qml.sh" || exit 1
. "$LIB_DIR/verify-files.sh" || exit 1
. "$LIB_DIR/verify-assets.sh" || exit 1
. "$LIB_DIR/verify-tests.sh" || exit 1
. "$LIB_DIR/verify-i18n.sh" || exit 1

verify_setup_qt6

# Expected warning categories for any QML KWin effect: KWin types without
# qmltypes, unused imports and Loader patterns. unqualified is NOT admitted:
# delegates run under "pragma ComponentBehavior: Bound" and qualify their outer
# ids, so a new implicit context lookup (the LSP's loudest diagnostic) fails the
# battery. missing-property/incompatible-type are NOT admitted either: that
# runtime noise (dynamic delegates, Node-typed solid, scalar->vector3d splat) is
# silenced with qmllint disable comments at the site.
ALLOWED='import unused-imports id-shadows-member property-override unresolved-type'

fail=0
note() { printf '%s\n' "$*"; }
bad() {
  note "FALLO: $*"
  fail=1
}

# 1. qmllint needs the QML file list (NUL-delimited, spaces-safe).
mapfile -d '' files < <(find package -name '*.qml' -print0 | sort -z)

verify_check_qmllint
verify_check_qmlformat "$@"
verify_check_files
verify_check_assets
verify_check_tests
verify_check_i18n
verify_check_modelbytes
verify_check_assimp
verify_check_reuse

exit "$fail"
