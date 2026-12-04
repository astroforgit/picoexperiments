# Start Celeste (celeste.xex) in Altirra with the persistent VBXE profile.
#
#   .\run.ps1              fast load, profile's video standard
#   .\run.ps1 -Pal         force PAL   (-Ntsc forces NTSC)
#   .\run.ps1 -Debugger    open Altirra's debugger as well
#   .\run.ps1 -SlowLoad    load through normal-speed SIO like real hardware
param(
    [string] $XexPath,
    [string] $AltirraPath,
    [switch] $Pal,
    [switch] $Ntsc,
    [switch] $Debugger,
    [switch] $SlowLoad,
    [switch] $Standard
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\..\atari-vbxe-toolkit\scripts\AltirraTools.psm1') -Force

if (-not $XexPath) {
    $filename = if ($Standard) { 'celeste-standard.xex' } else { 'celeste.xex' }
    $XexPath = Join-Path $PSScriptRoot $filename
}

if (-not (Test-Path -LiteralPath $XexPath -PathType Leaf)) {
    throw ('Game executable not found (' + $XexPath + '). Run build.sh first.')
}
$emulator = Get-AltirraPath -ExplicitPath $AltirraPath
$image = (Resolve-Path -LiteralPath $XexPath).ProviderPath

# The stock profile starts with the 800XL base hardware.
$arguments = @('/nosi', '/w', '/noautoprofile', '/nobasic')
if ($Standard) {
    $arguments += @('/tempprofile','/hardware','800xl','/memsize','64K','/cleardevices')
    if (-not $Ntsc -and -not $Pal) { $arguments += '/pal' }
}
if (-not $SlowLoad) { $arguments += @('/siopatch', '/fastboot') }
if ($Pal) { $arguments += '/pal' }
if ($Ntsc) { $arguments += '/ntsc' }
if ($Debugger) { $arguments += '/debug' }
$arguments += '/run'
$arguments += ('"' + $image + '"')

$process = Start-Process -FilePath $emulator -ArgumentList $arguments -PassThru
Write-Output ('Celeste started in Altirra (PID ' + $process.Id + ')')
Write-Output 'Controls: joystick or WASD move; fire, O or X jump; 2nd button, joy 2 fire, P, SPACE, C or SHIFT dash'
