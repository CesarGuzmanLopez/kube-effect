#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
#
# kube-effect installer: dependencies, the KWin/Effect package, the three
# kwinrc keys, a best-effort KWin reconfigure, the environment.d entry for
# QML_XHR_ALLOW_FILE_READ (user models need it) and the local
# QML bytecode cache (scripts/qml-cache.sh). It runs from a checkout or piped
# from the network:
#
#   scripts/install.sh
#   scripts/install.sh --system --yes
#   curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --system --yes
#
# Flags: --yes --dry-run --system --no-deps --ref <tag|branch> --help
# Env:   KUBE_REPO (repository URL), KUBE_REF (tag or branch override),
#        KUBE_SRC (local source tree; skips the fetch, used by tests),
#        KUBE_NO_CACHE=1 (skip the QML precompile),
#        QMLCACHEGEN=/path/to/qmlcachegen and QML_IMPORT=/path/to/qml
#        (overrides for scripts/qml-cache.sh)
#
# With no checkout it installs the repository's DEFAULT BRANCH, so re-running
# the same command updates an installed effect (kpackagetool6 --upgrade).
#
# Exit codes: 0 done, 1 fatal (missing tool, old version), 2 unsupported
# distro or bad usage. It only runs the package manager, kpackagetool6 and
# kwriteconfig6: no service, no daemon.

set -uo pipefail

REPO=${KUBE_REPO:-https://github.com/CesarGuzmanLopez/kube-effect}
REPO=${REPO%.git}

usage() {
  cat <<'EOF'
kube-effect installer

Usage: install.sh [options]

  --yes        never prompt (package installs, tool bootstrap)
  --dry-run    print every command; change nothing
  --system     install system-wide (needs sudo: kpackagetool6 --global and
               /etc/xdg/kwinrc); default is a per-user install
  --no-deps    skip the package installation (dependencies already present)
  --ref <ref>  fetch this tag or branch instead of the default branch
  --help       this text

Env: KUBE_REPO overrides the repository URL, KUBE_REF is the --ref override,
KUBE_SRC=/path installs from a local tree instead of fetching one.
KUBE_NO_CACHE=1 skips the QML precompile; QMLCACHEGEN=/path and
QML_IMPORT=/path override qml-cache.sh tool/import detection.

Without a local checkout it installs the default branch of the repository:
re-run the same command to update an installed effect. --ref pins a tag or
branch when you need a fixed one.

After installing, scripts/qml-cache.sh precompiles the installed QML/JS bytecode
with this machine's Qt6 qmlcachegen (optional; skipped if the tool is missing
or with KUBE_NO_CACHE=1). No compiled files travel in the package.

Minimums: Plasma/KWin 6.5, Qt 6.9. Read the script before piping it to bash.
EOF
}

# Local checkout (or KUBE_SRC tree): use the repository libraries directly.
SELF_PATH="${BASH_SOURCE[0]:-}"
SELF_DIR=""
if [ -n "$SELF_PATH" ] && [ -f "$SELF_PATH" ]; then
  SELF_DIR=$(cd -- "$(dirname -- "$(readlink -f -- "$SELF_PATH")")" && pwd) || SELF_DIR=""
fi
LIB_DIR=""
if [ -n "$SELF_DIR" ] && [ -f "$SELF_DIR/lib/install-common.sh" ]; then
  LIB_DIR="$SELF_DIR/lib"
elif [ -n "${KUBE_SRC:-}" ] && [ -f "$KUBE_SRC/scripts/lib/install-common.sh" ]; then
  LIB_DIR="$KUBE_SRC/scripts/lib"
fi

# Main flow for install.sh (kept inline so the installer needs one less
# library file to load).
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

if [ -n "$LIB_DIR" ]; then
  . "$LIB_DIR/install-common.sh" || exit 1
  . "$LIB_DIR/install-distro.sh" || exit 1
  . "$LIB_DIR/install-source.sh" || exit 1
  . "$LIB_DIR/install-effect.sh" || exit 1
  install_main "$@"
  exit $?
fi

# Piped/remote bootstrap: no local libraries are available, so this block only
# parses enough flags to fetch the repository tree and then runs its installer.
ORIG_ARGS=("$@")
boot_ref="${KUBE_REF:-}"
boot_dry_run=0
boot_assume_yes=0
boot_with_deps=1
while [ $# -gt 0 ]; do
  case $1 in
  -h | --help)
    usage
    exit 0
    ;;
  --dry-run) boot_dry_run=1 ;;
  --ref)
    [ $# -ge 2 ] || {
      printf 'kube-effect: --ref needs a value (try --help)\n' >&2
      exit 2
    }
    case $2 in -*) {
      printf 'kube-effect: --ref needs a tag or branch, not another flag (try --help)\n' >&2
      exit 2
    } ;; esac
    boot_ref=$2
    shift
    ;;
  --ref=*)
    boot_ref=${1#*=}
    case $boot_ref in "" | -*) {
      printf 'kube-effect: --ref needs a tag or branch (try --help)\n' >&2
      exit 2
    } ;; esac
    ;;
  -y | --yes) boot_assume_yes=1 ;;
  --system) ;;
  --no-deps) boot_with_deps=0 ;;
  *)
    printf 'kube-effect: unknown flag: %s (try --help)\n' "$1" >&2
    exit 2
    ;;
  esac
  shift
done

if [ -n "${KUBE_SRC:-}" ]; then
  printf 'kube-effect: KUBE_SRC=%s has no scripts/lib (incomplete checkout)\n' "$KUBE_SRC" >&2
  exit 1
fi

net_git() {
  if command -v timeout >/dev/null 2>&1; then
    timeout 25 git "$@"
  else
    git "$@"
  fi
}

branch=""
if [ -z "$boot_ref" ]; then
  if command -v git >/dev/null 2>&1; then
    branch=$(net_git ls-remote --symref "$REPO" HEAD 2>/dev/null | sed -n 's|^ref: refs/heads/\([^[:space:]]*\).*|\1|p' | head -1) || branch=""
  fi
  [ -n "$branch" ] || branch=main
fi
target="${boot_ref:-$branch}"

boot_mode=tarball
if command -v git >/dev/null 2>&1; then
  boot_mode=git
fi

bootstrap_pm() {
  local id="" like="" token
  if [ -r /etc/os-release ]; then
    id=$(sed -n 's/^ID=//p' /etc/os-release | tr -d '"' | head -1)
    like=$(sed -n 's/^ID_LIKE=//p' /etc/os-release | tr -d '"' | head -1)
  fi
  case $id in
  arch | archarm | manjaro | endeavouros | garuda | artix | cachyos)
    printf 'pacman'
    return 0
    ;;
  debian | ubuntu | linuxmint | pop | neon | kde-neon | kali | zorin | elementary | mx)
    printf 'apt'
    return 0
    ;;
  fedora | nobara | rhel | rocky | almalinux | centos)
    printf 'dnf'
    return 0
    ;;
  opensuse* | suse | sles | tumbleweed)
    printf 'zypper'
    return 0
    ;;
  esac
  for token in $like; do
    case $token in
    arch)
      printf 'pacman'
      return 0
      ;;
    debian | ubuntu)
      printf 'apt'
      return 0
      ;;
    fedora | rhel | centos)
      printf 'dnf'
      return 0
      ;;
    suse | opensuse)
      printf 'zypper'
      return 0
      ;;
    esac
  done
  return 1
}

bootstrap_ensure_tool() {
  local tool=$1 pm
  command -v "$tool" >/dev/null 2>&1 && return 0
  if [ "$boot_dry_run" -eq 1 ]; then
    printf "bootstrap: '%s' is missing; would install it\n" "$tool" >&2
    return 0
  fi
  if [ "$boot_with_deps" -eq 0 ]; then
    printf "kube-effect: '%s' is missing; --no-deps skips package installs, so install '%s' by hand (or re-run without --no-deps)\n" "$tool" "$tool" >&2
    exit 1
  fi
  pm=$(bootstrap_pm) || {
    printf "kube-effect: '%s' is missing and no supported package manager was found\n" "$tool" >&2
    exit 1
  }
  printf "kube-effect: warning: '%s' is missing\n" "$tool" >&2
  if [ "$boot_assume_yes" -eq 0 ] && (: </dev/tty >/dev/tty) 2>/dev/null; then
    printf "Install '%s' with %s? [Y/n] " "$tool" "$pm" >/dev/tty
    IFS= read -r reply </dev/tty || reply=""
    case $reply in
    n | N | no | No | NO)
      printf 'kube-effect: %s is required to fetch the source\n' "$tool" >&2
      exit 1
      ;;
    esac
  fi
  if [ "$(id -u)" -ne 0 ]; then
    if ! sudo -n true 2>/dev/null; then
      if (: </dev/tty) 2>/dev/null; then
        sudo -v </dev/tty || exit 1
      else
        printf "kube-effect: '%s' needs root and there is no terminal for the password\n" "$tool" >&2
        exit 1
      fi
    fi
  fi
  case $pm in
  pacman)
    sudo_if_root=(sudo)
    [ "$(id -u)" -eq 0 ] && sudo_if_root=()
    "${sudo_if_root[@]}" pacman -S --needed --noconfirm "$tool" </dev/null || exit 1
    ;;
  apt)
    sudo_if_root=(sudo)
    [ "$(id -u)" -eq 0 ] && sudo_if_root=()
    "${sudo_if_root[@]}" env DEBIAN_FRONTEND=noninteractive apt-get update </dev/null ||
      printf "kube-effect: warning: 'apt-get update' failed; continuing with the local package lists\n" >&2
    "${sudo_if_root[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y "$tool" </dev/null || exit 1
    ;;
  dnf)
    sudo_if_root=(sudo)
    [ "$(id -u)" -eq 0 ] && sudo_if_root=()
    "${sudo_if_root[@]}" dnf install -y "$tool" </dev/null || exit 1
    ;;
  zypper)
    sudo_if_root=(sudo)
    [ "$(id -u)" -eq 0 ] && sudo_if_root=()
    "${sudo_if_root[@]}" zypper --non-interactive install "$tool" </dev/null || exit 1
    ;;
  esac
}

if [ "$boot_mode" = tarball ]; then
  bootstrap_ensure_tool curl
  bootstrap_ensure_tool tar
fi

if [ "$boot_dry_run" -eq 1 ]; then
  if [ "$boot_mode" = git ]; then
    clone_args=(clone --depth 1)
    [ -n "$boot_ref" ] && clone_args+=(--branch "$boot_ref")
    printf '  would run: git %s %s %s\n' "$(printf '%q ' "${clone_args[@]}" | sed 's/ $//')" "$REPO" "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX/src"
  else
    printf '  would run: curl -fsSL -o %s %s/archive/%s.tar.gz\n' "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX/src.tar.gz" "$REPO" "$target"
    printf '  would run: tar -xzf %s -C %s\n' "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX/src.tar.gz" "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX"
  fi
  printf 'dry run: nothing was installed or written.\n'
  exit 0
fi

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX") || {
  printf 'kube-effect: cannot create a temporary directory\n' >&2
  exit 1
}
cleanup_boot() {
  if [ -n "${work_dir:-}" ] && [ -d "$work_dir" ]; then
    rm -rf "$work_dir"
  fi
}
trap cleanup_boot EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ "$boot_mode" = git ]; then
  clone_cmd=(clone --depth 1)
  [ -n "$boot_ref" ] && clone_cmd+=(--branch "$boot_ref")
  git "${clone_cmd[@]}" "$REPO" "$work_dir/src" </dev/null || {
    printf 'kube-effect: git clone failed\n' >&2
    exit 1
  }
  src_dir="$work_dir/src"
else
  fetch=(curl -fsSL)
  case $REPO in
  https://*) fetch+=(--proto '=https' --tlsv1.2) ;;
  *) printf 'kube-effect: warning: KUBE_REPO is not https; the tarball download is not TLS-pinned\n' >&2 ;;
  esac
  "${fetch[@]}" -o "$work_dir/src.tar.gz" "$REPO/archive/$target.tar.gz" </dev/null || {
    printf 'kube-effect: download failed\n' >&2
    exit 1
  }
  tar -xzf "$work_dir/src.tar.gz" -C "$work_dir" </dev/null || {
    printf 'kube-effect: extract failed\n' >&2
    exit 1
  }
  src_dir=$(find "$work_dir" -maxdepth 1 -mindepth 1 -type d -name 'kube-effect-*' | head -1)
  [ -n "$src_dir" ] || {
    printf 'kube-effect: the tarball did not contain a kube-effect-* directory\n' >&2
    exit 1
  }
fi

[ -f "$src_dir/package/metadata.json" ] || {
  printf 'kube-effect: the fetched tree has no package/metadata.json\n' >&2
  exit 1
}

KUBE_SRC="$src_dir" KUBE_SRC_ORIGIN="remote ($REPO @ $target)" \
  bash "$src_dir/scripts/install.sh" ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}
exit $?
