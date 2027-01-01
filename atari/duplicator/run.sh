#!/usr/bin/env bash
# Starts Kwantowe Atari in Altirra: stock 64 KB 800XL, PAL, with sound.   ./run.sh [-Ntsc]
set -eu
cd "$(dirname "$0")"
if [ ! -f bin/kwantowe-atari.xex ]; then ./build.sh; fi
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/run.ps1")" "$@"
