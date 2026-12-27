param([switch] $Disk, [string] $AltirraPath, [switch] $SmokeTest)
$ErrorActionPreference = 'Stop'
if (!$AltirraPath) { $AltirraPath = $env:ALTIRRA_PATH }
$paths = @($AltirraPath, "$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe",
    "$env:USERPROFILE\Desktop\atari\emulator\Altirra64.exe",
    "$env:LOCALAPPDATA\Altirra\Altirra64.exe")
foreach ($name in 'Altirra64.exe','Altirra.exe') {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { $paths += $cmd.Source }
}
$exe = $paths | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
if (!$exe) { throw 'Set ALTIRRA_PATH to your Altirra executable or pass -AltirraPath.' }
$format = if ($Disk) { 'atr' } else { 'xex' }
$action = if ($Disk) { '/bootrw' } else { '/run' }
$folder = Join-Path $env:LOCALAPPDATA "Maszynka-130XE\$format"
if ($SmokeTest) { $folder = Join-Path $env:TEMP "Maszynka-Test-$format" }
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$profile = Join-Path $folder '130xe.ini'
if ($SmokeTest -or !(Test-Path -LiteralPath $profile)) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'pal.ini') -Destination $profile
}
$image = Join-Path $folder "Maszynka-130XE.$format"
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Maszynka-130XE.$format") -Destination $image
$options = @('/nosi','/w','/portablealt',('"' + $profile + '"'),'/noautoprofile',
    '/hardware','800xl','/memsize','128K','/pal','/nobasic','/nostereo',
    '/cleardevices','/siopatch','/fastboot',$action,('"' + $image + '"'))
if ($SmokeTest) {
    $capture = Join-Path $folder 'title.png'
    $options += @('/autotest','/debug','/debugcmd:"gcr $545000"',
        ('/debugcmd:".autotest_saveimage \"' + $capture + '\""'),'/debugcmd:".autotest_exit"')
    $p = Start-Process -FilePath $exe -WindowStyle Hidden -ArgumentList $options -PassThru
    if (!$p.WaitForExit(90000)) { throw 'Altirra did not complete the smoke test' }
    Get-Item -LiteralPath $capture
} else {
    Start-Process -FilePath $exe -ArgumentList $options
}
