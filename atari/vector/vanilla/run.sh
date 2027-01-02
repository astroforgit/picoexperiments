#!/usr/bin/env bash
# Start kosmotronik-vanilla.car in Altirra as a stock Atari (a CAR image must be mounted as a cartridge).  ./run.sh build: build it first.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [ "${1:-}" = build ] || [ ! -e "$here/kosmotronik-vanilla.car" ]; then "$here/build.sh"; fi
export KOSMO_CART="$(wslpath -w "$(realpath -e "$here/kosmotronik-vanilla.car")")"
export KOSMO_TOOLS="$(wslpath -w "$(realpath -e "$here/../../../atari-vbxe-toolkit/scripts/AltirraTools.psm1")")"
export WSLENV="${WSLENV:+$WSLENV:}KOSMO_CART:KOSMO_TOOLS"
exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
    $ErrorActionPreference = "Stop"
    Import-Module $env:KOSMO_TOOLS -Force
    $argsList = @("/nosi", "/w", "/noautoprofile", "/cart", (([string][char]34) + $env:KOSMO_CART + [char]34))
    $proc = Start-Process -FilePath (Get-AltirraPath) -ArgumentList $argsList -PassThru
    Write-Output ("Mounted {0} in Altirra PID {1}" -f $env:KOSMO_CART, $proc.Id)
'
