# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Shared state, logging, command rendering and argument parsing for install.sh.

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

install_parse_args() {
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
}

install_setup_tty() {
  # Piped stdin is the script itself: prompts and sudo read the terminal
  # instead. No terminal (CI, cron) means --yes, so nothing ever blocks.
  if (: </dev/tty >/dev/tty) 2>/dev/null; then
    have_tty=1
    exec 3</dev/tty 4>/dev/tty
  fi
  [ "$have_tty" -eq 1 ] || assume_yes=1
}
