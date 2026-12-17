# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Steps 1-2 of scripts/verify.sh: qmllint and qmlformat.

verify_check_qmllint() {
  # 1. qmllint: any error (or non-zero exit) fails; warnings only in the
  # admitted categories. NUL-delimited array: spaces-safe, and an empty find
  # fails explicitly instead of letting qmllint read stdin.
  if [ "${#files[@]}" -eq 0 ]; then
    bad "qmllint: no .qml files under package/"
  else
    log=$(mktemp "${TMPDIR:-/tmp}/kube-qmllint.XXXXXX")
    # -I tools/kwin-stub: typeinfo for org.kde.kwin (the upstream links that
    # module into kwin_wayland via ecm_add_qml_module QT_NO_PLUGIN: no qmldir on
    # disk). Lint-only stub; nothing here travels in package/.
    "$QMLLINT" -I "$QML_IMPORT" -I "$(pwd)/tools/kwin-stub" "${files[@]}" >"$log" 2>&1
    rc=$?
    if grep -q '^Error:' "$log"; then
      bad "qmllint: errors"
      grep '^Error:' "$log" | head -20
    elif [ "$rc" -ne 0 ]; then
      bad "qmllint: exit $rc"
      head -20 "$log"
    fi
    # Only the CATEGORY line counts: a snippet echoed under the warning can end
    # with an index expression (litMats[palette]) and a bare ']' would report
    # "palette" as a new category.
    new=$(grep -E '^(Warning|Info): ' "$log" | grep -oE '\[[a-z-]+\]$' | tr -d '[]' | sort -u | grep -vE "^($(echo "$ALLOWED" | tr ' ' '|'))$" || true)
    if [ -n "$new" ]; then
      bad "qmllint: categorías nuevas: $new"
      grep -vE "\[($(echo "$ALLOWED" | tr ' ' '|'))\]" "$log" | head -20
    elif [ "$rc" -eq 0 ]; then
      note "qmllint: OK (solo categorías admitidas)"
    fi
    rm -f "$log"
  fi
}

verify_check_qmlformat() {
  # 2. qmlformat: el árbol debe estar formateado (IndentWidth=2 via .qmlformat.ini)
  if [ "${1:-}" = "--fix" ]; then
    [ "${#files[@]}" -gt 0 ] || return 0
    if "$QMLFORMAT" -i "${files[@]}"; then
      note "qmlformat: aplicado"
    else
      bad "qmlformat: --fix falló"
    fi
  else
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/kube-qmlfmt.XXXXXX")
    dirty=0
    for f in "${files[@]}"; do
      "$QMLFORMAT" "$f" >"$tmp/o" 2>/dev/null || {
        dirty=1
        continue
      }
      # sha256sum (coreutils) instead of cmp: diffutils is not in the CI image.
      if [ "$(sha256sum "$tmp/o" | cut -d" " -f1)" != "$(sha256sum "$f" | cut -d" " -f1)" ]; then
        note "qmlformat: sin formatear: $f"
        dirty=1
      fi
    done
    rm -rf "$tmp"
    if [ "$dirty" -eq 0 ]; then
      note "qmlformat: OK"
    else
      bad "qmlformat: ejecuta scripts/verify.sh --fix"
    fi
  fi
}
