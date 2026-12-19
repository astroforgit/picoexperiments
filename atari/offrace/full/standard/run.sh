#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile \
    -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run.ps1")" "$@"
