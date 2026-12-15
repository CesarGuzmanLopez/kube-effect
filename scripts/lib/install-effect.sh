# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Effect installation, QML cache precompilation and kwinrc configuration.

effect_dest() {
  if [ "$system_install" -eq 1 ]; then
    printf '%s' "/usr/share/kwin/effects/$EFFECT_ID"
  else
    printf '%s' "${XDG_DATA_HOME:-$HOME/.local/share}/kwin/effects/$EFFECT_ID"
  fi
}

metadata_version() {
  sed -n 's/.*"Version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$1" | head -1
}

# Precompile the installed QML/JS into the machine's Qt disk-cache format with
# its own qmlcachegen (scripts/qml-cache.sh). Units are stamped with the source
# MD5, so a later update falls back to the source; a missing tool or a failed
# file only loses the optimization, never the effect.
precompile_qml() {
  local dest=$1 ui="$1/contents/ui" cache_script="$src_dir/scripts/qml-cache.sh"
  if [ ! -f "$cache_script" ]; then
    warn "scripts/qml-cache.sh missing from the source tree; skipping the local QML cache"
    return 0
  fi
  if [ ! -d "$ui" ]; then
    warn "installed UI directory missing: $ui; skipping the local QML cache"
    return 0
  fi
  if [ "$system_install" -eq 1 ]; then
    run_root bash "$cache_script" --clean "$ui" || warn "QML precompile failed; KWin will compile and cache QML at runtime"
  else
    run bash "$cache_script" --clean "$ui" || warn "QML precompile failed; KWin will compile and cache QML at runtime"
  fi
}

install_effect() {
  local pkg_dir="$src_dir/package" action=--install dest
  if ! command -v kpackagetool6 >/dev/null 2>&1; then
    if [ "$dry_run" -eq 1 ]; then
      warn "kpackagetool6 is missing (KPackage); the real run would stop here"
    else
      die "kpackagetool6 is missing (KPackage); install kpackage / kpackagetool6 / kf6-kpackage, or re-run without --no-deps"
    fi
  fi
  # A dry run with a remote source never fetched the tree: there is no
  # metadata.json to read yet.
  if [ "$dry_run" -eq 0 ] || [ -d "$src_dir" ]; then
    [ -f "$pkg_dir/metadata.json" ] || die "no package/metadata.json in $src_dir"
  fi
  local show_args=(--type KWin/Effect)
  [ "$system_install" -eq 1 ] && show_args+=(--global)
  if kpackagetool6 "${show_args[@]}" --show "$EFFECT_ID" >/dev/null 2>&1; then
    action=--upgrade
    if [ "$dry_run" -eq 1 ]; then
      note "effect: already installed; would upgrade"
    else
      note "effect: already installed, upgrading"
    fi
  else
    if [ "$dry_run" -eq 1 ]; then
      note "effect: would install"
    else
      note "effect: installing"
    fi
  fi
  if [ "$system_install" -eq 1 ]; then
    run_root kpackagetool6 --global --type KWin/Effect "$action" "$pkg_dir" || die "kpackagetool6 failed"
  else
    run kpackagetool6 --type KWin/Effect "$action" "$pkg_dir" || die "kpackagetool6 failed"
  fi
  dest=$(effect_dest)
  if [ "$dry_run" -eq 1 ]; then
    note "effect: would verify $dest/metadata.json"
    note "qml cache: would precompile QML/JS bytecode into $dest/contents/ui"
    return 0
  fi
  [ -f "$dest/metadata.json" ] || die "kpackagetool6 reported success but $dest/metadata.json is missing"
  note "effect: $dest (version $(metadata_version "$dest/metadata.json"))"
  precompile_qml "$dest"
}

configure() {
  local cfg
  if [ "$system_install" -eq 1 ]; then
    cfg=/etc/xdg/kwinrc
  else
    cfg=${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc
  fi
  if ! command -v kwriteconfig6 >/dev/null 2>&1; then
    warn "kwriteconfig6 is missing (KConfig); set [Effect-$EFFECT_ID] LowQuality=false and [Plugins] ${EFFECT_ID}Enabled=true in $cfg by hand"
    return 0
  fi
  # Only these two keys: every other value in the file stays untouched. A
  # failed write must never read as "configured".
  local rc=0
  if [ "$system_install" -eq 1 ]; then
    run_root kwriteconfig6 --file "$cfg" --group "Effect-$EFFECT_ID" --key LowQuality false || rc=1
    run_root kwriteconfig6 --file "$cfg" --group Plugins --key "${EFFECT_ID}Enabled" true || rc=1
  else
    run kwriteconfig6 --file "$cfg" --group "Effect-$EFFECT_ID" --key LowQuality false || rc=1
    run kwriteconfig6 --file "$cfg" --group Plugins --key "${EFFECT_ID}Enabled" true || rc=1
  fi
  if [ "$rc" -ne 0 ]; then
    warn "could not write both keys into $cfg; set [Effect-$EFFECT_ID] LowQuality=false and [Plugins] ${EFFECT_ID}Enabled=true by hand"
    return 1
  fi
  if [ "$dry_run" -eq 1 ]; then
    note "would configure $cfg: LowQuality=false, ${EFFECT_ID}Enabled=true"
  else
    note "configured $cfg: LowQuality=false, ${EFFECT_ID}Enabled=true"
  fi
  note ""
  note "Apply it to the running session:"
  note "  qdbus6 org.kde.KWin /KWin reconfigure"
  note "A QML change needs a KWin restart: KWin caches effect QML per compositor"
  note "process, so log out and back in (or restart the nested session)."
}
