# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Main flow for install.sh.

install_main() {
  install_parse_args "$@"
  install_setup_tty

  # Root never owns a desktop session: a per-user install would land in /root
  # and the running KWin would never see it. Make the mode explicit instead.
  if [ "$(id -u)" -eq 0 ] && [ "$system_install" -eq 0 ]; then
    if [ "$dry_run" -eq 1 ]; then
      warn "running as root: a real run would stop here (pass --system)"
    else
      die "running as root: pass --system for a system-wide install, or run the installer as your desktop user"
    fi
  fi

  detect_distro
  if [ -z "$pm" ]; then
    generic_hint
    exit 2
  fi
  note "distro: ID=${os_id:-?}${os_like:+ (ID_LIKE=$os_like)}, package manager: $pm"
  note "mode: $([ "$system_install" -eq 1 ] && echo system-wide || echo per-user)$([ "$dry_run" -eq 1 ] && echo ', dry-run')"

  # The gate runs before any download: an old Plasma never fetches the tree.
  check_versions
  resolve_source
  note "source: $src_origin"
  [ -n "$src_dir" ] || die "internal: the source was not resolved"

  install_deps
  install_effect
  # A failed kwinrc write is a warning: the effect itself is already installed.
  configure || true
  # Both best-effort and never fatal.
  reconfigure_kwin
  configure_env_xhr || true

  note ""
  if [ "$dry_run" -eq 1 ]; then
    note "dry run: nothing was installed or written."
  else
    note "done. kube-effect enabled and built-in Cube disabled (both register Meta+C)."
  fi
}
