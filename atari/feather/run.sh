#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-standard}" in
  standard) if (( $# )); then shift; fi
    exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile \
      -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run-standard.ps1")" "$@";;
  intro) shift
    exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile \
      -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run-standard.ps1")" -Intro "$@";;
  vbxe) shift
    exec ../../atari-vbxe-toolkit/scripts/run-xex.sh "$PWD/feather-vbxe.xex" "$@";;
  *) echo 'Usage: ./run.sh [standard [-Ntsc] | intro [-Ntsc] | vbxe]' >&2; exit 2;;
esac
