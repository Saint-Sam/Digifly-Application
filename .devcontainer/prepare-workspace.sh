#!/bin/bash
set -euo pipefail

mode=${1:?Use backup or activate}
persistent=${DIGIFLY_PERSISTENT_WORKSPACE:-/workspaces/Digifly-Application/.digifly-workstation}
legacy="$HOME/Digifly Workstation Workspace"
parent=$(dirname "$persistent")
case "$persistent" in
  /workspaces/*) ;;
  *) printf 'Persistent Workstation storage must be under /workspaces.\n' >&2; exit 1 ;;
esac

same_workspace() {
  diff -qr --no-dereference -- "$legacy" "$persistent"
}

case "$mode" in
  backup)
    if [[ -L "$legacy" && $(readlink -- "$legacy") == "$persistent" && -d "$persistent" ]]; then
      printf 'Workstation already uses persistent storage at %s\n' "$persistent"
      exit 0
    fi
    if [[ ! -e "$legacy" && ! -L "$legacy" ]]; then
      printf 'No existing Workstation workspace to copy.\n'
      exit 0
    fi
    if [[ ! -d "$legacy" || -L "$legacy" ]]; then
      printf 'The existing workspace is not a regular directory. Preserve it before rebuilding.\n' >&2
      exit 1
    fi
    if [[ -e "$persistent" || -L "$persistent" ]]; then
      [[ -d "$persistent" && ! -L "$persistent" ]]
      same_workspace
    else
      staging=$(mktemp -d "$parent/.digifly-copy.XXXXXX")
      cp -a -- "$legacy/." "$staging/"
      diff -qr --no-dereference -- "$legacy" "$staging"
      mv -T --no-clobber -- "$staging" "$persistent"
      same_workspace
    fi
    printf 'Verified complete workspace copy at %s\n' "$persistent"
    ;;
  activate)
    if [[ -L "$legacy" ]]; then
      if [[ $(readlink -- "$legacy") == "$persistent" && -d "$persistent" && ! -L "$persistent" && -w "$persistent" ]]; then
        printf 'Workstation data: %s\n' "$persistent"
        exit 0
      fi
      printf 'The existing workspace link needs review before startup.\n' >&2
      exit 1
    fi
    if [[ -e "$legacy" ]]; then
      printf 'Run the workspace backup before rebuilding. The existing workspace is still at %s\n' "$legacy" >&2
      exit 1
    fi
    if [[ -L "$persistent" ]]; then
      printf 'The persistent workspace must be a directory.\n' >&2
      exit 1
    fi
    install -d -m 700 -- "$persistent"
    [[ -w "$persistent" ]]
    ln -s -- "$persistent" "$legacy"
    printf 'Workstation data: %s\n' "$persistent"
    ;;
  *) printf 'Use backup or activate.\n' >&2; exit 2 ;;
esac
