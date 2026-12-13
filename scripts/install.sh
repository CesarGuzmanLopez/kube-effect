#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
#
# kube-effect installer: dependencies, the KWin/Effect package and the two
# kwinrc keys. It runs from a checkout or piped from the network:
#
#   scripts/install.sh
#   scripts/install.sh --system --yes
#   curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --system --yes
#
# Flags: --yes --dry-run --system --no-deps --ref <tag|branch> --help
# Env:   KUBE_REPO (repository URL), KUBE_REF (tag or branch override),
#        KUBE_SRC (local source tree; skips the fetch, used by tests)
#
# With no checkout it installs the repository's DEFAULT BRANCH, so re-running
# the same command updates an installed effect (kpackagetool6 --upgrade).
#
# Exit codes: 0 done, 1 fatal (missing tool, old version), 2 unsupported
# distro or bad usage. Nothing here runs unattended on its own: no service,
# no daemon, only the package manager, kpackagetool6 and kwriteconfig6.

set -u

REPO=${KUBE_REPO:-https://github.com/CesarGuzmanLopez/kube-effect}
REPO=${REPO%.git}
MIN_KWIN=6.5
MIN_QT=6.9
EFFECT_ID=kube-effect

assume_yes=0
dry_run=0
system_install=0
with_deps=1
ref=""
have_tty=0
src_dir=""
src_origin=""
work_dir=""
branch=""
pm=""
os_id=""
os_like=""
kwin_version=""
qt_version=""
declare -a deps=()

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

Without a local checkout it installs the default branch of the repository:
re-run the same command to update an installed effect. --ref pins a tag or
branch when you need a fixed one.

Minimums: Plasma/KWin 6.5, Qt 6.9. Read the script before piping it to bash.
EOF
}

note() { printf '%s\n' "$*"; }
warn() { printf 'kube-effect: warning: %s\n' "$*" >&2; }
die() {
  printf 'kube-effect: %s\n' "$*" >&2
  exit 1
}
die_usage() {
  printf 'kube-effect: %s (try --help)\n' "$*" >&2
  exit 2
}

version_ge() { # version_ge <have> <min>: 0 when have >= min
  local IFS=.
  local -a have_parts=() min_parts=()
  read -r -a have_parts <<<"$1"
  read -r -a min_parts <<<"$2"
  local i x y
  for i in 0 1 2; do
    x=${have_parts[i]:-0}
    y=${min_parts[i]:-0}
    if [ "$((10#$x))" -gt "$((10#$y))" ]; then return 0; fi
    if [ "$((10#$x))" -lt "$((10#$y))" ]; then return 1; fi
  done
  return 0
}

quote_cmd() { # readable, re-runnable rendering of a command
  local out="" arg
  for arg in "$@"; do out+="$(printf '%q ' "$arg")"; done
  printf '%s' "${out% }"
}

run() { # run <cmd...>: print it, then execute (dry-run only prints)
  if [ "$dry_run" -eq 1 ]; then
    printf '  would run: %s\n' "$(quote_cmd "$@")"
    return 0
  fi
  printf '  + %s\n' "$(quote_cmd "$@")"
  "$@"
}

run_nostdin() { # network and package commands: never eat the piped script
  if [ "$dry_run" -eq 1 ]; then
    printf '  would run: %s </dev/null\n' "$(quote_cmd "$@")"
    return 0
  fi
  printf '  + %s </dev/null\n' "$(quote_cmd "$@")"
  "$@" </dev/null
}

sudo_ready() { # ask for sudo only when a root step is about to run
  [ "$(id -u)" -eq 0 ] && return 0
  sudo -n true 2>/dev/null && return 0
  [ "$have_tty" -eq 1 ] || die "this step needs root and there is no terminal for the password; re-run as root or with sudo"
  note "sudo: password needed to install packages / write /etc/xdg"
  sudo -v <&3 || die "sudo was refused"
}

run_root() { # root steps never read stdin: a piped script keeps its bytes
  if [ "$(id -u)" -eq 0 ]; then
    run_nostdin "$@"
    return
  fi
  if [ "$dry_run" -eq 1 ]; then
    printf '  would run: sudo %s </dev/null\n' "$(quote_cmd "$@")"
    return 0
  fi
  sudo_ready
  run_nostdin sudo "$@"
}

ask() { # ask "question" -> 0 yes, 1 no; no terminal means yes
  local reply
  [ "$assume_yes" -eq 1 ] && return 0
  [ "$have_tty" -eq 1 ] || return 0
  printf '%s [Y/n] ' "$1" >&4
  IFS= read -r -u 3 reply || reply=""
  case $reply in
  n | N | no | No | NO) return 1 ;;
  esac
  return 0
}

# ---------------------------------------------------------------- args ---
while [ $# -gt 0 ]; do
  case $1 in
  -y | --yes) assume_yes=1 ;;
  --dry-run) dry_run=1 ;;
  --system) system_install=1 ;;
  --no-deps) with_deps=0 ;;
  --ref)
    [ $# -ge 2 ] || die_usage "--ref needs a value"
    case $2 in -*) die_usage "--ref needs a tag or branch, not another flag" ;; esac
    ref=$2
    shift
    ;;
  --ref=*)
    ref=${1#*=}
    case $ref in "" | -*) die_usage "--ref needs a tag or branch" ;; esac
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *) die_usage "unknown flag: $1" ;;
  esac
  shift
done

# Piped stdin is the script itself: prompts and sudo read the terminal
# instead. No terminal (CI, cron) means --yes, so nothing ever blocks.
if (: </dev/tty >/dev/tty) 2>/dev/null; then
  have_tty=1
  exec 3</dev/tty 4>/dev/tty
fi
[ "$have_tty" -eq 1 ] || assume_yes=1

# ------------------------------------------------------------- distro ---
detect_distro() {
  if [ -r /etc/os-release ]; then
    os_id=$(sed -n 's/^ID=//p' /etc/os-release | tr -d '"' | head -1)
    os_like=$(sed -n 's/^ID_LIKE=//p' /etc/os-release | tr -d '"' | head -1)
  fi
  case $os_id in
  arch | manjaro | endeavouros | garuda | artix | cachyos) pm=pacman ;;
  debian | ubuntu | linuxmint | pop | neon | kde-neon) pm=apt ;;
  fedora | nobara) pm=dnf ;;
  opensuse* | suse | sles | tumbleweed) pm=zypper ;;
  esac
  if [ -z "$pm" ]; then
    local token
    # shellcheck disable=SC2086 # ID_LIKE is a space-separated list by design
    for token in $os_like; do
      case $token in
      arch) pm=pacman ;;
      debian | ubuntu) pm=apt ;;
      fedora | rhel) pm=dnf ;;
      suse | opensuse) pm=zypper ;;
      esac
      [ -n "$pm" ] && break
    done
  fi
  if [ -n "$pm" ] && ! command -v "$pm" >/dev/null 2>&1; then
    warn "'$pm' is not on PATH; treating this system as unsupported"
    pm=""
  fi
  case $pm in
  pacman)
    # Arch/Manjaro: everything ships in one Quick3D package (Helpers and
    # AssetUtils included); kpackage carries kpackagetool6.
    deps=(qt6-quick3d qt6-declarative assimp qt6-multimedia kpackage qt6-imageformats)
    ;;
  apt)
    # Debian/Ubuntu: the QML modules are split (helpers/assetutils/shapes);
    # libassimp5 is the assimp runtime in Debian 13 / Ubuntu 24.04 and
    # kpackagetool6 is its own binary package (verified in trixie).
    deps=(qml6-module-qtquick3d qml6-module-qtquick3d-helpers qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes libassimp5 qml6-module-qtmultimedia kpackagetool6 qt6-image-formats-plugins)
    ;;
  dnf)
    # Fedora: kf6-kpackage ships /usr/bin/kpackagetool6.
    deps=(qt6-qtquick3d assimp qt6-qtmultimedia kf6-kpackage qt6-qtimageformats)
    ;;
  zypper)
    # openSUSE Tumbleweed: QML modules live in qt6-quick3d-imports, the
    # KF6 tool in kf6-kpackage. Tumbleweed ships assimp 6 (libassimp6);
    # Leap 15.6 is Plasma 5 and out of scope. If the name moves, the
    # script warns and keeps going instead of failing the run.
    deps=(qt6-quick3d qt6-quick3d-imports libassimp6 qt6-multimedia qt6-multimedia-imports kf6-kpackage qt6-imageformats)
    ;;
  esac
}

generic_hint() {
  note "Unsupported distribution (ID=${os_id:-unknown}${os_like:+, ID_LIKE=$os_like}); nothing was installed."
  note "Install these packages with your package manager, then re-run with --no-deps:"
  note "  QtQuick3D runtime + Helpers + AssetUtils"
  note "    Arch        qt6-quick3d"
  note "    Debian      qml6-module-qtquick3d qml6-module-qtquick3d-helpers qml6-module-qtquick3d-assetutils"
  note "    Fedora      qt6-qtquick3d"
  note "    openSUSE    qt6-quick3d qt6-quick3d-imports"
  note "  assimp for .glb (assimp / libassimp5 / libassimp6)"
  note "  QtMultimedia for the video background (qt6-multimedia / qml6-module-qtmultimedia)"
  note "  KPackage tool (kpackage / kpackagetool6 / kf6-kpackage)"
  note "  EXR image plugin for the factory background (qt6-imageformats / qt6-image-formats-plugins)"
  local self=scripts/install.sh
  [ -f "$0" ] && self=$0
  note "Then run the installer from a checkout: KUBE_SRC=<tree> $self --no-deps"
}

# ---------------------------------------------------------- fetch tool ---
net_git() {
  if command -v timeout >/dev/null 2>&1; then
    timeout 25 git "$@"
  else
    git "$@"
  fi
}

resolve_target() {
  # --ref / KUBE_REF wins: a fixed tag or branch, never the moving one.
  if [ -n "$ref" ]; then
    return 0
  fi
  if [ -n "${KUBE_REF:-}" ]; then
    ref=$KUBE_REF
    return 0
  fi
  # No override: follow the repository's own default branch, so re-running the
  # installer updates. The clone asks for it implicitly; the NAME is only
  # needed for the tarball URL and the journal line, so a failed lookup (or no
  # git at all, which is the tarball path) falls back to main.
  if command -v git >/dev/null 2>&1; then
    branch=$(net_git ls-remote --symref "$REPO" HEAD 2>/dev/null | sed -n 's|^ref: refs/heads/\([^[:space:]]*\).*|\1|p' | head -1) || branch=""
  fi
  if [ -z "$branch" ]; then
    branch=main
  fi
}

ensure_tool() { # ensure_tool <name>: bootstrap a fetch dependency
  command -v "$1" >/dev/null 2>&1 && return 0
  if [ "$dry_run" -eq 1 ]; then
    note "bootstrap: '$1' is missing; would install it with $pm"
    return 0
  fi
  warn "'$1' is missing"
  [ -n "$pm" ] || die "'$1' is missing and there is no supported package manager to install it"
  ask "Install '$1' with $pm?" || die "'$1' is required to fetch the source"
  install_packages "$1" || die "could not install '$1'"
  command -v "$1" >/dev/null 2>&1 || die "'$1' is still missing after the install"
}

tarball_url() { # a tag, a branch, or the resolved default branch
  printf '%s/archive/%s.tar.gz' "$REPO" "${ref:-$branch}"
}

cleanup_work() {
  if [ -n "$work_dir" ] && [ "$dry_run" -eq 0 ] && [ -d "$work_dir" ]; then
    rm -rf "$work_dir"
  fi
}

resolve_source() {
  if [ -n "${KUBE_SRC:-}" ]; then
    [ -f "$KUBE_SRC/package/metadata.json" ] || die "KUBE_SRC=$KUBE_SRC is not a kube-effect tree (no package/metadata.json)"
    src_dir=$KUBE_SRC
    src_origin="local source (KUBE_SRC=$KUBE_SRC)"
    return 0
  fi
  # Piped runs have no script file: $0 is "bash", so there is no sibling
  # package/ and the source has to be fetched.
  local script_path=$0 dir=""
  if [ -f "$script_path" ]; then
    dir=$(cd -- "$(dirname -- "$script_path")" 2>/dev/null && pwd) || dir=""
    if [ -n "$dir" ] && [ -f "$dir/../package/metadata.json" ]; then
      src_dir=$(cd -- "$dir/.." && pwd)
      src_origin="local checkout ($src_dir)"
      return 0
    fi
  fi
  resolve_target
  local mode=tarball
  if command -v git >/dev/null 2>&1; then
    mode=git
  else
    ensure_tool curl
    ensure_tool tar
  fi
  src_origin="remote ($REPO @ ${ref:-$branch})"
  # --ref pins a tag or branch; with no override the clone takes the
  # repository's default branch and stays updatable by re-running.
  local -a clone_cmd=(clone --depth 1)
  if [ -n "$ref" ]; then
    clone_cmd+=(--branch "$ref")
  fi
  # The tarball path is GitHub-only (/archive/<ref>.tar.gz): a mirror of the
  # repository needs git, never KUBE_REPO + curl.
  local -a fetch=(curl -fsSL)
  case $REPO in
  https://*) fetch+=(--proto '=https' --tlsv1.2) ;;
  *) warn "KUBE_REPO is not https; the tarball download is not TLS-pinned" ;;
  esac
  if [ "$dry_run" -eq 1 ]; then
    # Nothing is fetched: print the planned paths and commands only.
    work_dir="${TMPDIR:-/tmp}/kube-effect-install.XXXXXX"
    if [ "$mode" = git ]; then
      run_nostdin git "${clone_cmd[@]}" "$REPO" "$work_dir/src"
      src_dir="$work_dir/src"
    else
      run_nostdin "${fetch[@]}" -o "$work_dir/src.tar.gz" "$(tarball_url)"
      run_nostdin tar -xzf "$work_dir/src.tar.gz" -C "$work_dir"
      src_dir="$work_dir/kube-effect-<version>"
    fi
    return 0
  fi
  work_dir=$(mktemp -d "${TMPDIR:-/tmp}/kube-effect-install.XXXXXX") || die "cannot create a temporary directory"
  trap cleanup_work EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  if [ "$mode" = git ]; then
    # The clone reads no stdin: a piped script must keep its own bytes.
    run_nostdin git "${clone_cmd[@]}" "$REPO" "$work_dir/src" || die "git clone failed"
    src_dir="$work_dir/src"
  else
    run_nostdin "${fetch[@]}" -o "$work_dir/src.tar.gz" "$(tarball_url)" || die "download failed"
    run_nostdin tar -xzf "$work_dir/src.tar.gz" -C "$work_dir" || die "extract failed"
    src_dir=$(find "$work_dir" -maxdepth 1 -mindepth 1 -type d -name 'kube-effect-*' | head -1)
    [ -n "$src_dir" ] || die "the tarball did not contain a kube-effect-* directory"
  fi
  [ -f "$src_dir/package/metadata.json" ] || die "the fetched tree has no package/metadata.json"
}

# ------------------------------------------------------------- versions ---
detect_versions() {
  if command -v kwin_wayland >/dev/null 2>&1; then
    kwin_version=$(kwin_wayland --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | tail -1) || kwin_version=""
  fi
  local out=""
  if command -v qtpaths6 >/dev/null 2>&1; then
    out=$(qtpaths6 --qt-version 2>/dev/null) || out=""
  fi
  if [ -z "$out" ] && command -v qmake6 >/dev/null 2>&1; then
    out=$(qmake6 -query QT_VERSION 2>/dev/null) || out=""
  fi
  if [ -z "$out" ] && [ -x /usr/lib/qt6/bin/qtpaths ]; then
    out=$(/usr/lib/qt6/bin/qtpaths --qt-version 2>/dev/null) || out=""
  fi
  if [ -z "$out" ]; then
    # Runtime-only systems ship no qtpaths6 (Debian puts it in
    # qt6-base-dev-tools): ask the package database for the runtime version.
    case $pm in
    apt)
      for p in libqt6core6t64 libqt6core6; do
        out=$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null) || out=""
        [ -n "$out" ] && break
      done
      ;;
    pacman) out=$(pacman -Q qt6-base 2>/dev/null | awk '{print $2}') || out="" ;;
    dnf) out=$(rpm -q --qf '%{VERSION}' qt6-qtbase 2>/dev/null) || out="" ;;
    zypper) out=$(rpm -q --qf '%{VERSION}' libQt6Core6 2>/dev/null) || out="" ;;
    esac
  fi
  qt_version=$(printf '%s' "$out" | grep -oE '[0-9]+(\.[0-9]+)+' | head -1) || qt_version=""
}

version_hints() {
  case $pm in
  pacman)
    kwin_hint="kwin"
    qt_hint="qt6-base"
    ;;
  apt)
    kwin_hint="kwin-wayland"
    qt_hint="qt6-base-dev-tools"
    ;;
  dnf)
    kwin_hint="kwin"
    qt_hint="qt6-qtbase"
    ;;
  zypper)
    kwin_hint="kwin6"
    qt_hint="libqt6core6"
    ;;
  *)
    kwin_hint="kwin / kwin-wayland"
    qt_hint="qt6-base / qt6-qtbase"
    ;;
  esac
}

check_versions() {
  detect_versions
  version_hints
  [ -n "$kwin_version" ] || die "cannot detect KWin ('kwin_wayland --version' failed or the tool is missing). It ships in: $kwin_hint"
  note "detected: KWin $kwin_version, Qt ${qt_version:-unknown}"
  version_ge "$kwin_version" "$MIN_KWIN" || die "KWin $kwin_version is below the $MIN_KWIN minimum; kube-effect needs Plasma $MIN_KWIN or newer"
  [ -n "$qt_version" ] || die "cannot detect Qt (qtpaths6 --qt-version, qmake6 -query QT_VERSION and /usr/lib/qt6/bin/qtpaths all failed). It ships in: $qt_hint"
  version_ge "$qt_version" "$MIN_QT" || die "Qt $qt_version is below the $MIN_QT minimum; kube-effect needs Qt $MIN_QT or newer"
}

# ------------------------------------------------------------ packages ---
pkg_available() {
  # A name that does not resolve on this release warns instead of killing
  # the whole transaction (package names move between distro versions).
  [ "$dry_run" -eq 1 ] && return 0
  case $pm in
  pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
  apt) apt-cache show "$1" >/dev/null 2>&1 ;;
  dnf) dnf -q info "$1" >/dev/null 2>&1 ;;
  zypper) zypper -q info "$1" >/dev/null 2>&1 ;;
  *) return 1 ;;
  esac
}

install_packages() {
  local -a list=()
  local p
  for p in "$@"; do
    if pkg_available "$p"; then
      list+=("$p")
    else
      warn "package '$p' is not available here; skipping it (install the equivalent by hand)"
    fi
  done
  if [ "${#list[@]}" -eq 0 ]; then
    warn "no package of the list is available for $pm"
    return 1
  fi
  note "packages: ${list[*]}"
  case $pm in
  pacman) run_root pacman -S --needed --noconfirm "${list[@]}" ;;
  apt) run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "${list[@]}" ;;
  dnf) run_root dnf install -y "${list[@]}" ;;
  zypper) run_root zypper --non-interactive install "${list[@]}" ;;
  *) return 1 ;;
  esac
}

install_deps() {
  if [ "$with_deps" -eq 0 ]; then
    note "dependencies: skipped (--no-deps)"
    return 0
  fi
  install_packages "${deps[@]}" || warn "some dependencies could not be installed; a missing module only costs its feature (see the README)"
}

# -------------------------------------------------------------- effect ---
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
    return 0
  fi
  [ -f "$dest/metadata.json" ] || die "kpackagetool6 reported success but $dest/metadata.json is missing"
  note "effect: $dest (version $(metadata_version "$dest/metadata.json"))"
}

# ------------------------------------------------------------------ cfg ---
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

# ----------------------------------------------------------------- main ---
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

note ""
if [ "$dry_run" -eq 1 ]; then
  note "dry run: nothing was installed or written."
else
  note "done. Enable the effect in System Settings -> Desktop Effects if it is still off,"
  note "and disable the built-in Cube (both register Meta+C)."
fi
