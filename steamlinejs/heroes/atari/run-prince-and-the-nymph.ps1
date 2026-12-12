param([switch]$Check, [switch]$Cartridge, [string]$AltirraPath)
$ErrorActionPreference = 'Stop'
$image = Join-Path $PSScriptRoot 'prince-and-the-nymph.xex'
$story = Join-Path $PSScriptRoot 'prince-and-the-nymph.atr'
$module = Join-Path $PSScriptRoot 'AltirraTools.psm1'
if (-not (Test-Path -LiteralPath $module -PathType Leaf)) {
    $module = Join-Path $PSScriptRoot '../../../atari-vbxe-toolkit/scripts/AltirraTools.psm1'
}
if ($Cartridge) {
    $image = Join-Path $PSScriptRoot 'prince-and-the-nymph.car'
    $required = @($image, $module)
} else {
    $required = @($image, $story, $module)
}
foreach ($file in $required) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Required game file not found: $file" }
}
if ($Check) {
    Write-Output "Game: $image"
    if (!$Cartridge) { Write-Output "Story disk: $story" }
    exit 0
}
Import-Module $module -Force
$emulator = Get-AltirraPath -ExplicitPath $AltirraPath
# Preserve the user's configured hardware and persistent VBXE profile.
# /disk attaches the companion image to D1; /run loads the game executable.
$arguments = @('/nosi', '/w', '/noautoprofile')
if ($Cartridge) {
    $arguments += @('/cart', ('"' + $image + '"'))
} else {
    $arguments += @('/disk', ('"' + $story + '"'), '/run', ('"' + $image + '"'))
}
$process = Start-Process -FilePath $emulator -ArgumentList $arguments -PassThru
Write-Output ('Started Altirra PID ' + $process.Id)
Write-Output ('Game: ' + $image)
if (!$Cartridge) { Write-Output ('Story disk D1: ' + $story) }
