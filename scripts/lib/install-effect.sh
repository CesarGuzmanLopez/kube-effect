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
  local ui="$1/contents/ui" cache_script="$src_dir/scripts/qml-cache.sh"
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
  # --show answers for any scope (a user copy makes the --global query
  # succeed too), so the scope comes from --list, which does respect
  # --global. Upgrading in the wrong scope fails with
  # "Plugin kube-effect is not installed."
  local scope=none
  if kpackagetool6 --global --type KWin/Effect --list 2>/dev/null | grep -qx "$EFFECT_ID"; then
    scope=global
  elif kpackagetool6 --type KWin/Effect --list 2>/dev/null | grep -qx "$EFFECT_ID"; then
    scope=user
  fi
  if [ "$system_install" -eq 1 ]; then
    if [ "$scope" = user ]; then
      # The user copy shadows the system one: remove it before the global install.
      note "effect: removing the user copy so the system install wins"
      if [ "$dry_run" -eq 1 ]; then
        note "would run: kpackagetool6 --type KWin/Effect --remove $EFFECT_ID"
      else
        kpackagetool6 --type KWin/Effect --remove "$EFFECT_ID" || die "kpackagetool6 could not remove the user copy"
      fi
      scope=none
    fi
    if [ "$scope" = global ]; then action=--upgrade; else action=--install; fi
  else
    case $scope in
    user) action=--upgrade ;;
    global) die "kube-effect is installed system-wide; re-run with --system (sudo) to upgrade it, or remove the system copy first" ;;
    *) action=--install ;;
    esac
  fi
  if [ "$action" = "--upgrade" ]; then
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
  local cfg user_cfg=${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc
  if [ "$system_install" -eq 1 ]; then
    cfg=/etc/xdg/kwinrc
  else
    cfg=$user_cfg
  fi
  if ! command -v kwriteconfig6 >/dev/null 2>&1; then
    warn "kwriteconfig6 is missing (KConfig); set [Effect-$EFFECT_ID] LowQuality=false, [Plugins] ${EFFECT_ID}Enabled=true and [Plugins] cubeEnabled=false in $cfg by hand"
    return 0
  fi
  # Only these three keys: every other value in the file stays untouched. A
  # failed write must never read as "configured".
  local rc=0
  if [ "$system_install" -eq 1 ]; then
    run_root kwriteconfig6 --file "$cfg" --group "Effect-$EFFECT_ID" --key LowQuality false || rc=1
    run_root kwriteconfig6 --file "$cfg" --group Plugins --key "${EFFECT_ID}Enabled" true || rc=1
    run_root kwriteconfig6 --file "$cfg" --group Plugins --key cubeEnabled false || rc=1
    # KWin reads plugin enablement from the USER kwinrc at startup: keys
    # only in /etc/xdg/kwinrc were observed ignored after a compositor
    # restart (kube-effect stayed unloaded, built-in Cube loaded). Write
    # the same keys to the installing user's file too, no sudo needed.
    run kwriteconfig6 --file "$user_cfg" --group "Effect-$EFFECT_ID" --key LowQuality false || rc=1
    run kwriteconfig6 --file "$user_cfg" --group Plugins --key "${EFFECT_ID}Enabled" true || rc=1
    run kwriteconfig6 --file "$user_cfg" --group Plugins --key cubeEnabled false || rc=1
  else
    run kwriteconfig6 --file "$cfg" --group "Effect-$EFFECT_ID" --key LowQuality false || rc=1
    run kwriteconfig6 --file "$cfg" --group Plugins --key "${EFFECT_ID}Enabled" true || rc=1
    run kwriteconfig6 --file "$cfg" --group Plugins --key cubeEnabled false || rc=1
  fi
  if [ "$rc" -ne 0 ]; then
    warn "could not write all keys into $cfg; set [Effect-$EFFECT_ID] LowQuality=false, [Plugins] ${EFFECT_ID}Enabled=true and [Plugins] cubeEnabled=false by hand"
    return 1
  fi
  if [ "$dry_run" -eq 1 ]; then
    note "would configure $cfg: LowQuality=false, ${EFFECT_ID}Enabled=true, cubeEnabled=false"
    if [ "$system_install" -eq 1 ]; then
      note "would also configure $user_cfg: same keys (plugin enablement is read from the user kwinrc at startup)"
    fi
  else
    note "configured $cfg: LowQuality=false, ${EFFECT_ID}Enabled=true, cubeEnabled=false"
    if [ "$system_install" -eq 1 ]; then
      note "configured $user_cfg: same keys (plugin enablement is read from the user kwinrc at startup)"
    fi
  fi
  # Disabling the plugin leaves Cube=Meta+C in kglobalshortcutsrc, and
  # kglobalacceld grants a key to the action with the lowest serial. Clearing
  # the shortcut is a desktop-session change, so only print the hint.
  warn "Cube shortcut collision: [kwin] Cube=Meta+C remains in kglobalshortcutsrc"
  warn "even with cubeEnabled=false, so kglobalacceld can give Meta+C to the"
  warn "built-in Cube. Clear it by hand, then log out and back in:"
  note "  kwriteconfig6 --file kglobalshortcutsrc --group kwin --key Cube none"
  note ""
  note "Apply it to the running session:"
  note "  qdbus6 org.kde.KWin /KWin reconfigure"
  note "A package/QML update needs a KWin restart: KWin caches effect QML and"
  note "assets per compositor process, so run 'qdbus6 org.kde.KWin /KWin replace'"
  note "or log out and back in (which also applies QML_XHR_ALLOW_FILE_READ)."
}

reconfigure_kwin() {
  # The kwinrc keys only reach the running session after a reconfigure.
  # Best-effort and never fatal: without a D-Bus session or a client tool the
  # user runs the printed command. qdbus6 does not exist on every distro, so
  # gdbus and dbus-send are accepted too.
  local hint="qdbus6 org.kde.KWin /KWin reconfigure" rc=1
  if [ "$dry_run" -eq 1 ]; then
    note "would run: $hint (when a D-Bus session is present)"
    return 0
  fi
  if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    note "no D-Bus session here; apply the new keys with: $hint"
    return 0
  fi
  if command -v qdbus6 >/dev/null 2>&1; then
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 && rc=0
  elif command -v gdbus >/dev/null 2>&1; then
    gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 && rc=0
  elif command -v dbus-send >/dev/null 2>&1; then
    dbus-send --session --dest=org.kde.KWin --print-reply /KWin org.kde.KWin.reconfigure >/dev/null 2>&1 && rc=0
  else
    warn "no D-Bus client (qdbus6, gdbus, dbus-send); apply the new keys with: $hint"
    return 0
  fi
  if [ "$rc" -eq 0 ]; then
    note "KWin reconfigured in the running session"
  else
    warn "KWin reconfigure was refused; run: $hint"
  fi
  # reconfigure reloads kwinrc keys only. The running compositor keeps its
  # cached QML and decoded assets until it restarts; replacing KWin from an
  # installer is intrusive and can drop the D-Bus call mid-flight, so print
  # the exact command instead of running it automatically. environment.d is
  # sourced at login, so QML_XHR_ALLOW_FILE_READ also needs a re-login for
  # user .glb models to load.
  note ""
  note "Running-session cache: KWin keeps cached QML/assets until it restarts."
  note "To load the new package in place: qdbus6 org.kde.KWin /KWin replace"
  note "If images or user models stay invisible, log out and back in so"
  note "environment.d's QML_XHR_ALLOW_FILE_READ=1 takes effect."
  return 0
}

configure_env_xhr() {
  # User .glb models are read over XHR, which Qt gates behind
  # QML_XHR_ALLOW_FILE_READ. systemd 256+ and Plasma source environment.d at
  # login, so the installer drops its own file there. Only this file is ever
  # managed: anything else in the directory is left alone.
  local conf tmp rc line='QML_XHR_ALLOW_FILE_READ=1'
  if [ "$system_install" -eq 1 ]; then
    conf=/etc/xdg/environment.d/kube-effect.conf
  else
    conf=${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/kube-effect.conf
  fi
  if [ -f "$conf" ]; then
    if grep -qxF "$line" "$conf" 2>/dev/null; then
      note "environment: $conf already sets $line"
      return 0
    fi
    warn "$conf exists with other content; leaving it alone (add '$line' by hand for user models)"
    return 0
  fi
  if [ "$dry_run" -eq 1 ]; then
    note "would write $line into $conf (needs a re-login to take effect)"
    return 0
  fi
  tmp=$(mktemp "${TMPDIR:-/tmp}/kube-effect-env.XXXXXX") || {
    warn "cannot stage the environment.d entry; add '$line' to $conf by hand"
    return 0
  }
  printf '%s\n' "$line" >"$tmp"
  rc=0
  if [ "$system_install" -eq 1 ]; then
    run_root install -D -m 644 "$tmp" "$conf" || rc=1
  else
    run install -D -m 644 "$tmp" "$conf" || rc=1
  fi
  rm -f -- "$tmp"
  if [ "$rc" -ne 0 ]; then
    warn "could not write $conf; add '$line' by hand"
    return 0
  fi
  note "environment: $conf sets $line (log out and back in so it takes effect)"
}
