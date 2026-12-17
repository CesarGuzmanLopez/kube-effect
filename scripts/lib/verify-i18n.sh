# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Step 9 of scripts/verify.sh: KCM i18n catalogues.

verify_check_i18n() {
  # 9. i18n: los 6 locales del KCM existen, cada catálogo compila, está COMPLETO
  # (0 fuzzy, 0 untranslated) y el .mo instalado es EXACTAMENTE el de ese po. Un
  # po sin msgmerge tras cambiar un texto compila igual y reporta 0 untranslated,
  # así que cada catálogo se compara contra un pot fresco (msgcmp). msgfmt
  # --statistics no cuenta las obsoletas (#~).
  i18n_ok=1
  tmpot=$(mktemp "${TMPDIR:-/tmp}/kube-pot.XXXXXX")
  have_pot=1
  if ! python3 scripts/i18n.py extract --output "$tmpot" >/dev/null; then
    bad "i18n: extract falló"
    i18n_ok=0
    have_pot=0
  fi
  # gettext is optional on a slim image: name the missing tool once instead of a
  # "msgmerge pendiente" verdict per locale.
  have_msgcmp=1
  if ! command -v msgcmp >/dev/null 2>&1; then
    bad "i18n: msgcmp no encontrado (gettext)"
    have_msgcmp=0
    i18n_ok=0
  fi
  for lang in es fr zh_CN ja de pt_BR; do
    mo="package/contents/locale/$lang/LC_MESSAGES/kwin_effect_kube_effect.mo"
    [ -s "$mo" ] || {
      bad "i18n: falta o vacío $mo"
      i18n_ok=0
    }
    # LC_ALL=C obligatorio: msgfmt --statistics localiza su salida ("traducción
    # difusa"/"mensaje sin traducir") y el parseo no casaría.
    tmpmo=$(mktemp "${TMPDIR:-/tmp}/kube-mo.XXXXXX")
    if ! stats=$(LC_ALL=C msgfmt --check --statistics -o "$tmpmo" "po/$lang.po" 2>&1); then
      bad "i18n: po/$lang.po no compila"
      i18n_ok=0
      rm -f "$tmpmo"
      continue
    fi
    fuzzy=$(printf '%s\n' "$stats" | grep -oE '[0-9]+ fuzzy' | grep -oE '[0-9]+' || true)
    untranslated=$(printf '%s\n' "$stats" | grep -oE '[0-9]+ untranslated' | grep -oE '[0-9]+' || true)
    if [ -n "$fuzzy" ] || [ -n "$untranslated" ]; then
      bad "i18n: po/$lang.po incompleto (${fuzzy:-0} fuzzy, ${untranslated:-0} untranslated)"
      i18n_ok=0
    fi
    if [ "$have_pot" -eq 1 ] && [ "$have_msgcmp" -eq 1 ] && ! msgcmp "po/$lang.po" "$tmpot" >/dev/null 2>&1; then
      bad "i18n: po/$lang.po no cubre los textos actuales (msgmerge pendiente)"
      i18n_ok=0
    fi
    if [ -s "$mo" ] && [ "$(sha256sum "$tmpmo" | cut -d" " -f1)" != "$(sha256sum "$mo" | cut -d" " -f1)" ]; then
      bad "i18n: $mo desactualizado (regenera: python3 scripts/i18n.py build)"
      i18n_ok=0
    fi
    rm -f "$tmpmo"
  done
  rm -f "$tmpot"
  [ "$i18n_ok" -eq 1 ] && note "i18n: 6 locales .mo presentes y al día, po compilan y completos (0 fuzzy, 0 untranslated)"
}
