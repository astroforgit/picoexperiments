#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if [ ! -f maszynka-stacja.car ]; then ./build.sh; fi
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run.ps1")" "$@"
