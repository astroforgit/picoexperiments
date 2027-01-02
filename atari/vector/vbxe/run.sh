#!/usr/bin/env bash
# Build everything and start the cartridge kosmotronik.car in Altirra with VBXE.  ./run.sh xex: the program file instead.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
"$here/build.sh"
scripts="$here/../../../atari-vbxe-toolkit/scripts"
if [ "${1:-}" = xex ]; then exec "$scripts/run-xex.sh" "$here/kosmotronik.xex"; fi
# a CAR image must be mounted as a cartridge, not loaded through the XEX loader
export KOSMO_CART="$(wslpath -w "$(realpath -e "$here/kosmotronik.car")")"
export KOSMO_TOOLS="$(wslpath -w "$(realpath -e "$scripts/AltirraTools.psm1")")"
export WSLENV="${WSLENV:+$WSLENV:}KOSMO_CART:KOSMO_TOOLS"
exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
    $ErrorActionPreference = "Stop"
    Import-Module $env:KOSMO_TOOLS -Force
    $argsList = @("/nosi", "/w", "/noautoprofile", "/cart", (([string][char]34) + $env:KOSMO_CART + [char]34))
    $proc = Start-Process -FilePath (Get-AltirraPath) -ArgumentList $argsList -PassThru
    Write-Output ("Mounted {0} in Altirra PID {1}" -f $env:KOSMO_CART, $proc.Id)
'
