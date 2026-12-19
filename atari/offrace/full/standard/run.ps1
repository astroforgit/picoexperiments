param([switch] $Xe, [switch] $Ntsc, [string] $AltirraPath)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\..\..\..\atari-vbxe-toolkit\scripts\AltirraTools.psm1') -Force
$exe = Get-AltirraPath -ExplicitPath $AltirraPath
$memory = if ($Xe) { "128K" } else { "64K" }
$file = if ($Xe) { "offrace-xe.xex" } else { "offrace-xl.xex" }
$image = Join-Path $PSScriptRoot $file
$profile = Join-Path $PSScriptRoot 'build\altirra-standard.ini'
if (!(Test-Path -LiteralPath $profile)) {
    New-Item -ItemType Directory -Force (Split-Path $profile) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\..\..\babajaga\altirra-standard-defaults.ini') -Destination $profile
}
$standard = if ($Ntsc) { '/ntsc' } else { '/pal' }
Start-Process $exe -ArgumentList @('/nosi','/w','/portablealt',('"' + $profile + '"'),
    '/noautoprofile','/hardware','800xl','/memsize',$memory,'/nobasic','/nostereo',
    '/cleardevices',$standard,'/siopatch','/fastboot','/run',('"' + $image + '"'))
