#!/usr/bin/env bash
# A CAR image must be mounted as a cartridge, not loaded through the XEX loader.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export DUSIOLEK_CART="$(wslpath -w "$(realpath -e "$here/Dusiolek-standard.car")")"
export DUSIOLEK_TOOLS="$(wslpath -w "$(realpath -e "$here/../../../atari-vbxe-toolkit/scripts/AltirraTools.psm1")")"
export WSLENV="${WSLENV:+$WSLENV:}DUSIOLEK_CART:DUSIOLEK_TOOLS"
exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
    $ErrorActionPreference = "Stop"
    Import-Module $env:DUSIOLEK_TOOLS -Force
    $argsList = @("/nosi", "/w", "/noautoprofile", "/cart", (([string][char]34) + $env:DUSIOLEK_CART + [char]34))
    $proc = Start-Process -FilePath (Get-AltirraPath) -ArgumentList $argsList -PassThru
    Write-Output ("Mounted {0} in Altirra PID {1}" -f $env:DUSIOLEK_CART, $proc.Id)
'
