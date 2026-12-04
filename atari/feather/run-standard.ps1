param([switch] $Ntsc, [string] $AltirraPath, [switch] $Intro)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\..\atari-vbxe-toolkit\scripts\AltirraTools.psm1') -Force
$exe = Get-AltirraPath -ExplicitPath $AltirraPath
$file = if ($Intro) { 'kurcze-blade-intro.xex' } else { 'feather-standard.xex' }
$image = Join-Path $PSScriptRoot $file
$profile = Join-Path $PSScriptRoot 'build\altirra-standard.ini'
if (!(Test-Path -LiteralPath $profile)) {
    New-Item -ItemType Directory -Force (Split-Path $profile) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\babajaga\altirra-standard-defaults.ini') -Destination $profile
}
$standard = if ($Ntsc) { '/ntsc' } else { '/pal' }
Start-Process $exe -ArgumentList @('/nosi','/w','/portablealt',('"' + $profile + '"'),
    '/noautoprofile','/hardware','800xl','/memsize','64K','/nobasic','/nostereo',
    '/cleardevices',$standard,'/siopatch','/fastboot','/run',('"' + $image + '"'))
