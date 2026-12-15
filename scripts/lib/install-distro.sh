# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Distro/package/version handling for install.sh.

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

detect_versions() {
  if command -v kwin_wayland >/dev/null 2>&1; then
    kwin_version=$(kwin_wayland --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | tail -1) || kwin_version=""
  fi
  local out="" tool qp cand p
  # Qt6 only: a host may also ship Qt5 qtpaths/qmake, so skip non-6 answers.
  for tool in qtpaths6 qtpaths; do
    command -v "$tool" >/dev/null 2>&1 || continue
    cand=$("$tool" --qt-version 2>/dev/null) || cand=""
    case "$cand" in
    6.*)
      out=$cand
      break
      ;;
    esac
  done
  if [ -z "$out" ]; then
    for tool in qmake6 qmake; do
      command -v "$tool" >/dev/null 2>&1 || continue
      cand=$("$tool" -query QT_VERSION 2>/dev/null) || cand=""
      case "$cand" in
      6.*)
        out=$cand
        break
        ;;
      esac
    done
  fi
  if [ -z "$out" ]; then
    # No Qt6 tool in PATH: probe common install prefixes across distros.
    for qp in \
      /usr/lib/qt6/bin/qtpaths /usr/lib64/qt6/bin/qtpaths \
      /usr/lib/qt6/libexec/qtpaths /usr/lib64/qt6/libexec/qtpaths \
      /usr/libexec/qt6/qtpaths \
      /usr/lib/*/qt6/bin/qtpaths /usr/lib/*/qt6/libexec/qtpaths; do
      [ -x "$qp" ] || continue
      cand=$("$qp" --qt-version 2>/dev/null) || cand=""
      case "$cand" in
      6.*)
        out=$cand
        break
        ;;
      esac
    done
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
  [ -n "$qt_version" ] || die "cannot detect Qt6 (qtpaths6/qtpaths --qt-version, qmake6/qmake -query QT_VERSION and common Qt6 paths all failed). It ships in: $qt_hint"
  version_ge "$qt_version" "$MIN_QT" || die "Qt $qt_version is below the $MIN_QT minimum; kube-effect needs Qt $MIN_QT or newer"
}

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
