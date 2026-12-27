#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if [[ ! -s Maszynka-130XE.xex || ! -s Maszynka-130XE.atr ]]; then ./build.sh; fi
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run.ps1")" "$@"
