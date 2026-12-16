# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
# Source fetching for install.sh (checkout, KUBE_SRC, git clone, tarball).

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
  if [ "$with_deps" -eq 0 ]; then
    die "'$1' is missing; --no-deps skips package installs, so install '$1' by hand (git / curl / tar from your package manager) or re-run without --no-deps"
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
    src_origin=${KUBE_SRC_ORIGIN:-"local source (KUBE_SRC=$KUBE_SRC)"}
    return 0
  fi
  # Piped runs have no script file: $0 is "bash", so there is no sibling
  # package/ and the source has to be fetched.
  local script_path=$0 dir=""
  if [ -f "$script_path" ]; then
    dir=$(cd -- "$(dirname -- "$(readlink -f -- "$script_path")")" 2>/dev/null && pwd) || dir=""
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
