param([string]$OutputDirectory, [switch]$CheckBossDesigns, [switch]$CheckAbilities, [switch]$CheckTitle, [switch]$CheckEdges, [switch]$CheckShield, [switch]$LongRun, [switch]$CheckDebugJump, [switch]$CheckSpriteWaves, [switch]$CheckBossActions, [switch]$CheckBossExit, [switch]$CheckBossPerformance, [switch]$CheckBossMeteorDeath, [switch]$CheckMeteorEdges, [switch]$CheckPendingSprites, [switch]$CheckClock, [switch]$CheckBossDefeat, [switch]$CheckWallVariants, [switch]$CheckLaserCleanup, [switch]$PerformanceContinuous, [string]$GamePath, [string]$FirstCycles='2625A00', [ValidateRange(1,9)][int]$DebugKey=1)
$ErrorActionPreference='Stop'
$game=Join-Path $PSScriptRoot 'kult-diabolic-nointro.xex' # the intro would delay every check by a minute
if ($GamePath) {$game=$GamePath}
if (!(Test-Path -LiteralPath $game)) {throw 'Build the XEX first.'}
$config=Join-Path $PSScriptRoot '..\..\babajaga\altirra-standard.ini'
$emulator=Join-Path $env:USERPROFILE 'OneDrive\Desktop\atari\emulator\Altirra64.exe'
if (!$OutputDirectory) {$OutputDirectory=Join-Path $PSScriptRoot 'verification'}
# Automated runs must keep advancing if another application takes focus.
# Use a disposable copy; never change the user's normal emulator profile.
$testConfig=[System.IO.Path]::GetTempFileName()
$profileText=[System.IO.File]::ReadAllText($config).Replace('"Pause when inactive" = 1','"Pause when inactive" = 0')
[System.IO.File]::WriteAllText($testConfig,$profileText,(New-Object System.Text.UTF8Encoding($false)))
$config=$testConfig
$log=Join-Path $OutputDirectory 'gameplay.log'
$commands=@(
('.logopen "'+$log+'"'),
('gcr $'+$FirstCycles),
('.autotest_saveimage "'+(Join-Path $OutputDirectory 'title.png')+'"'),
'e C0E7 03','gcr $200000',
('.autotest_saveimage "'+(Join-Path $OutputDirectory 'direct-start.png')+'"'),
'db 2D20 L10','db 2F00 L20','db 7A00 L30','db 7AC0 L30','db 743A L8',
# Enter selects New Game in the distributed title UI. The one-shot command
# uses the menu's normal input handler; no jump into gameplay or state bypass.
'gcr $989680',
('.autotest_saveimage "'+(Join-Path $OutputDirectory 'flight.png')+'"'),
'.gtia', 'db 3640 L40', 'db 2C0 L10', 'db 43FF L1','db 4E75 L10', 'db 4000 L10', 'db 22F L1', 'r',
'gcr $989680',
('.autotest_saveimage "'+(Join-Path $OutputDirectory 'flight-later.png')+'"'),
'db 43FF L1','db 4E75 L10','r','.logclose','.autotest_exit')
if ($CheckTitle) {
    $commands=@(foreach ($command in $commands) {
        if ($command -eq 'e C0E7 03') {
            'e C0E7 02';'gcr $100000'
            'e C0E7 03';'gcr $100000'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'options.png')+'"')
            'e C0E7 03';'gcr $100000';'db C0E0 L9'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'sound-off.png')+'"')
            'e C0E7 03';'gcr $100000'
            'e C0E7 02';'gcr $100000'
            'e C0E7 03';'gcr $100000';'db C0E9 L1'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'difficulty-normal.png')+'"')
            'e C0E7 03';'gcr $100000';'db C0E9 L1'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'difficulty-hard.png')+'"')
            'e C0E7 03';'gcr $100000';'db C0E9 L1'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'difficulty-easy.png')+'"')
            'e C0E7 04';'gcr $100000'
            'e C0E7 01';'gcr $100000'
            'e C0E7 03';'gcr $100000'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'high-scores.png')+'"')
            'e C0E7 04';'gcr $100000'
            'e C0E7 01';'gcr $100000'
            'e C0E7 01';'gcr $100000'
            'e C0E7 03';'gcr $100000'
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'credits.png')+'"')
            'e C0E7 03';'gcr $100000'
        }
        $command
    })
}
if ($CheckDebugJump -or $CheckAbilities) {
    # Protect the diagnostic pilot while waiting for the shortcut. A blocking
    # death animation does not poll keyboard shortcuts.
    $commands=@(foreach ($command in $commands) {
        if ($command -eq 'gcr $989680') {'e F0BF FF'; if ($DebugKey -eq 9) {'e F940 60';'e FA64 A9 01 EA'}}
        $command
    })
}
if ($CheckBossDesigns -or $CheckDebugJump -or $CheckSpriteWaves -or $CheckBossActions -or $CheckBossExit -or $CheckBossPerformance -or $CheckBossMeteorDeath -or $CheckMeteorEdges -or $CheckPendingSprites -or $CheckClock -or $CheckBossDefeat -or $CheckWallVariants) {
    $commands=$commands[0..($commands.Count-3)]
    # Request a diagnostic wave jump; the game has no number-key shortcut.
    $previewCycles=if ($DebugKey -ge 6) {'400000'} else {'989680'}
    # The distributed XEX stays unchanged.
    $commands+=@(('e 2D7E {0:X2}' -f $DebugKey),'gcr $200000',
        'e F398 00','e F0BF FF','db 2D20 L10','db FB8A L2','db FD04 L7',
        ('gcr $'+$previewCycles),
        ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'debug-boss.png')+'"'),
        'db 2D20 L10','r','.logclose','.autotest_exit')
}
if ($CheckDebugJump -and $DebugKey -eq 9) {
    $commands=$commands[0..($commands.Count-3)]
    # Diagnostic invulnerability keeps timing independent of pilot death.
    $commands+=@('e F940 60','e F398 00','e F0BF FF','db 4E6E L7','db FB8A L1')
    foreach ($sample in 1..28) {
        $commands+=@('e F0BF FF','gcr $400000','db 4E6E L7','db 2DC0 L1','db 2D23 L2','db FB8A L1',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('roam-'+$sample+'.png'))+'"'))
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckDebugJump -and $DebugKey -eq 8) {
    $commands=$commands[0..($commands.Count-3)]
    foreach ($sample in 1..12) {
        $commands+=@('e F0BF FF','gcr $70000','db 2DE8 L6',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('laser-'+$sample+'.png'))+'"'))
    }
    foreach ($pattern in @(2,5,6)) {
        $commands+=@( ('e 2DE8 01 32 {0:X2} 00' -f $pattern))
        foreach ($sample in 1..8) {
            $commands+=@('e F0BF FF','gcr $70000','db 2DE8 L6',
              ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('cross-'+$pattern+'-'+$sample+'.png'))+'"'))
        }
    }
    $commands+=@('r','.logclose','.autotest_exit')
}
if ($CheckLaserCleanup) {
    $commands=$commands[0..($commands.Count-3)]
    $commands+=@('e 2DE8 02 19 06 02','e F0BF FF','gcr $100000',
      'e F398 03','e F0BF 00','gcr $A00000',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'laser-after-respawn.png')+'"'),
      'e DF0C 60','e F939 EA EA EA','e F398 00','e F0BF FF',
      'e 2DE8 01 FF 06 00','e 74E8 00 00 00 00 00 00','gcr $100000',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'laser-cleaned.png')+'"'),
      'db 2DEC L2','r','.logclose','.autotest_exit')
}
if ($CheckWallVariants) {
    $commands=$commands[0..($commands.Count-3)]
    foreach ($variant in @(0,5,8)) {
        $commands+=@('e FD04 00','e F398 00','e F0BF FF','e 2D20 04 00 20 80 30',
          'e 2DC0 03 00 5D 04 01 00 03',('e 2DDC {0:X2}' -f $variant),
          'e 1BE0 00 00 00 00 00 00 00 00')
        foreach ($sample in 1..2) {
            $commands+=@('e F0BF FF','gcr $400000','db 2DDC L2','db 2DC0 L8','db 2D76 L8',
              ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('walls-'+$variant+'-'+$sample+'.png'))+'"'))
        }
    }
    $commands+=@('r','.logclose','.autotest_exit')
}
if ($CheckBossDefeat) {
    $commands=$commands[0..($commands.Count-3)]
    $guardian=if ($DebugKey -eq 6) {'01'} else {'00'}
    $commands+=@(('e FD04 '+$guardian),'e FD0A 00','e 2D20 04','e 2D22 00 58 30','e 2DC0 01 00','e 2D90 00','e F398 00','e F0BF FF')
    foreach ($frame in 1..28) {
        $commands+=@('gcr $20000','db 2DC0 L2','db 1BE0 L8','db E957 L2',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('defeat-'+$frame+'.png'))+'"'))
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckClock) {
    $commands=$commands[0..($commands.Count-3)]
    # Exercise the actual clock-key handler; leave the distributed XEX untouched.
    $clockCode=[System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'clock.bin'))
    $clockStatus=0; $clockKey=0
    for ($i=0; $i -lt $clockCode.Length-2; $i++) {
        if ($clockCode[$i] -eq 0xAD -and $clockCode[$i+2] -eq 0xD2) {
            if ($clockCode[$i+1] -eq 0x0F) {$clockStatus=0x2E00+$i}
            if ($clockCode[$i+1] -eq 0x09) {$clockKey=0x2E00+$i}
        }
    }
    if (!$clockStatus -or !$clockKey) {throw 'Clock input sites missing.'}
    $commands+=@('e F398 00','e F0BF FF','e 2D90 00 03 00 00 00',
      ('e {0:X4} A9 00 EA' -f $clockStatus),('e {0:X4} A9 17 EA' -f $clockKey),'gcr $20000',
      ('e {0:X4} AD 0F D2' -f $clockStatus),('e {0:X4} AD 09 D2' -f $clockKey),'db 2D90 L10',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'clock-active.png')+'"'),
      'gcr $300000','db 2D90 L10',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'clock-midpoint.png')+'"'),
      'gcr $300000','db 2D90 L10',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'clock-expired.png')+'"'),
      '.logclose','.autotest_exit')
}
if ($CheckPendingSprites) {
    $commands=$commands[0..($commands.Count-3)]
    # Hold the mover while exercising real render/scroll/restore loops.
    # Pending state and coordinates reproduce the incoming-edge placeholders.
    # Disable player-shot hits during the artificial hold so they cannot turn
    # these pending actors into intentionally visible explosion frames.
    $commands+=@('e 3B03 60','e F7F5 EA EA EA','e FD04 00','e 1BE0 00 00 00 00 00 00 00 00')
    foreach ($mode in @(2,3,0)) {
        $commands+=@(('e 2D20 {0:X2} 00' -f $mode),'e F398 00','e F0BF FF',
          'e 74E0 10 10 10 10 10 10 10 10','e 7482 00 00 00 00 00 00 00 00',
          'e 2D40 80 80 80 80 80 80 80 80','e 746A 00 10 20 30 40 50 60 70')
        if ($mode -eq 0) {$commands+=@('e 7444 60','e 7462 1C 1C 1C 1C 1C 1C 1C 1C')}
        else {$commands+=@('e 7444 00','e 7462 7C 7C 7C 7C 7C 7C 7C 7C')}
        foreach ($sample in 1..3) {
            $commands+=@('gcr $80000',
              ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('pending-'+$mode+'-'+$sample+'.png'))+'"'),
              'db 74A8 L20','db 2D20 L2','db 7444 L3')
        }
    }
    $commands+=@('e 3B03 4C','e F7F5 20 27 FA','gcr $200000',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'pending-resumed.png')+'"'),
      'db 2D20 L2','.logclose','.autotest_exit')
}
if ($CheckMeteorEdges) {
    $commands=$commands[0..($commands.Count-3)]
    foreach ($direction in @(1,2,3,6)) {
        $commands+=@('e F398 00','e F0BF FF','e 2D22 15','e FD0A 25',
          ('e 2DC0 05 00 5D 00 02 00 03 {0:X2}' -f $direction),
          'e 2D23 80 30','e 1BE0 00 00 00 00 00 00 00 00',
          'e 2DE0 00 28 38 48 58 68 78 88','gcr $400000',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('meteor-entry-'+$direction+'.png'))+'"'),
          'gcr $800000',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('meteor-moving-'+$direction+'.png'))+'"'),
          'e 2DC0 07','gcr $A00000',
          ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('meteor-drained-'+$direction+'.png'))+'"'),
          'db 2DC0 L9','db 1BE0 L8')
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckBossMeteorDeath) {
    $commands=$commands[0..($commands.Count-3)]
    # Real collision in the right-to-left meteor phase, with no immunity.
    # Scroll phase 1 reproduces the old respawn wait deadlock.
    $commands+=@('e 2DC0 05 00 5D 00 02 00 03 03','e 2D23 80 30',
      'e 2D22 15','e FD0A 25','e 2D61 00','e F398 00','e F0BF 00','e E957 0C 38','e 4E78 03',
      'e 758E 01','e 1BE0 00 01 00 00 00 00 00 00','e 1BE8 00 64 00 00 00 00 00 00',
      'e 2DE0 FF FF FF FF FF FF FF FF','gcr $200000',
      'db F398 L1','db 4E78 L1','db 758E L1','db 2DC0 L9',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'meteor-respawn.png')+'"'),
      'gcr $800000','db F398 L1','db 4E78 L1','db 2DC0 L9','db 2D22 L1','db FD0A L1','db 2D20 L1',
      ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'meteor-after-respawn.png')+'"'),
      '.logclose','.autotest_exit')
}
if ($CheckBossPerformance) {
    $commands=$commands[0..($commands.Count-3)]
    # Count actual controller updates over fixed emulated CPU-cycle windows.
    # Diagnostic wrapper and state changes never touch the executable on disk.
    $commands+=@('e 2DF8 EE F0 2D 4C C0 DA','e F80E 20 F8 2D')
    foreach ($sample in 1..8) {
        $commands+=@('e F398 00','e F0BF FF','e 2D22 FF','e FD0A FF')
        if ($sample -eq 1 -or !$PerformanceContinuous) {
            $commands+=@('e 2DC0 01 00 5D 00 01 00 03','e 2D23 58 30',
              'e 1BE0 01 01 01 01 01 01 00 00','e 1BD0 70 70 70 70 70 70 00 00',
              'e 1BD8 00 14 28 3C 50 64 00 00','e 1BC0 01 01 01 01 01 01 00 00')
        }
        $commands+=@('e 2DF0 00','gcr $100000','db 2DF0 L1')
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckBossDesigns) {
    $commands=$commands[0..($commands.Count-3)]
    foreach ($sector in 0..3) {
        foreach ($guardian in 0..1) {
            $commands+=@(('e 4E75 {0:X2}' -f $sector),('e FD04 {0:X2}' -f $guardian),
              'e F940 60','e F398 00','e F0BF FF','e 2D20 04 01 FF','e FD0A FF',
              'e 2DC0 01 00 FF 00 01 00 00','e 2D23 58 30','e 2DD2 00 00',
              'gcr $80000','db 2DDA L2',
              ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('design-'+$sector+'-'+$guardian+'.png'))+'"'))
        }
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckBossExit) {
    $commands=$commands[0..($commands.Count-3)]
    $commands+=@('e 2DC0 03 00 96 05 01','e 2D23 58 30','e 1BE0 00 00 00 00 00 00 00 00')
    foreach ($frame in 1..36) {
        $commands+=@('e F398 00','e F0BF FF','e 2D22 FF','e FD0A FF','gcr $18000',
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('boss-exit-'+$frame+'.png'))+'"'),
            'db 2DC0 L9','db 2D23 L2')
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($CheckBossActions -or $CheckSpriteWaves) {
    $commands=$commands[0..($commands.Count-3)]
    # Deterministic diagnostic seed; preserve the distributed executable.
    $commands+=@('e 2DC0 01 00 01','e 2DC4 01','e 2D23 58 30','e 1BE0 00 00 00 00 00 00 00 00')
    foreach ($frame in 1..48) {
        $commands+=@('e F398 00','e F0BF FF','e 2D22 FF','e FD0A FF','gcr $200000',
            ('.autotest_saveimage "'+(Join-Path $OutputDirectory ('boss-action-'+$frame+'.png'))+'"'),
            'db 2DC0 L9','db 2D23 L2','db 1740 L40','db FCFA L10','r')
    }
    $commands+=@('.logclose','.autotest_exit')
}
if ($LongRun) {
    $commands=$commands[0..($commands.Count-3)]
    $commands+=@('gcr $6000000','db C298 L2','r',
        ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'long-run.png')+'"'),
        '.logclose','.autotest_exit')
}
if ($CheckShield) {
    $commands=$commands[0..($commands.Count-3)]
    # Diagnostic visual check only; the executable is never patched.
    $commands+=@('e 2D61 11','e F0BF 20','e F398 00','e E957 30 38','gcr $40000',
        ('.autotest_saveimage "'+(Join-Path $OutputDirectory 'shield.png')+'"'),
        '.gtia','db 2D60 L4','.logclose','.autotest_exit')
}
if ($CheckEdges) {
    $commands=$commands[0..($commands.Count-3)]
    $commands+=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'verification\edge-check.commands')
    $commands+=@('gcr $80000',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'edges.png')+'"'),'.logclose','.autotest_exit')
}
if ($CheckAbilities) {
    # Protect the pilot before New Game: late invulnerability cannot cancel an
    # already-running blocking death animation, which intentionally ignores input.
    $commands=@(foreach ($command in $commands) {
        if ($command -eq 'e C0E7 03') {'e F940 60'}
        $command
    })
    $commands=$commands[0..($commands.Count-3)]
    $abilityCode=[System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'abilities.bin'))
    $fireRead=0; $keyStatus=0; $keyRead=0; $trig1Read=0
    for ($i=0; $i -lt $abilityCode.Length-2; $i++) {
        if ($abilityCode[$i] -eq 0xAD) {
            if ($abilityCode[$i+1] -eq 0x10 -and $abilityCode[$i+2] -eq 0xD0) {$fireRead=0xCE00+$i}
            if ($abilityCode[$i+1] -eq 0x0F -and $abilityCode[$i+2] -eq 0xD2) {$keyStatus=0xCE00+$i}
            if ($abilityCode[$i+1] -eq 0x09 -and $abilityCode[$i+2] -eq 0xD2) {$keyRead=0xCE00+$i}
            if ($abilityCode[$i+1] -eq 0x11 -and $abilityCode[$i+2] -eq 0xD0) {$trig1Read=0xCE00+$i}
        }
    }
    if (!$fireRead -or !$keyStatus -or !$keyRead -or !$trig1Read) {throw 'Ability input sites missing.'}
    # Second button: joystick 2 fire, pressed then released at its real read site.
    $use=@(('e {0:X4} A9 00 EA' -f $trig1Read),'gcr $30000',('e {0:X4} AD 11 D0' -f $trig1Read),'gcr $30000')
    $click=@(('e {0:X4} A9 00 EA' -f $fireRead),'gcr $30000',('e {0:X4} A9 01 EA' -f $fireRead),'gcr $30000')
    $tab=@(('e {0:X4} A9 00 EA' -f $keyStatus),('e {0:X4} A9 2C EA' -f $keyRead),'gcr $80000',('e {0:X4} AD 0F D2' -f $keyStatus),('e {0:X4} AD 09 D2' -f $keyRead),'gcr $80000','db F398 L1','db 4E50 L10')
    $commands+=@('e F398 00','e F0BF FF','gcr $200000','e F0BF FF','db F398 L1','e 2D91 03','e 4E77 03','e 2D70 03','e 4E51 00 00 00 00 00 00','e F24D 00 02 02 02 02')
    $commands+=$click
    $commands+=@('gcr $100000','db F398 L1','db 4E50 L10','db F24D L1')
    $commands+=$use
    $commands+=@('gcr $80000','db 2D90 L2','db F24D L1',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'time-active.png')+'"'))
    $commands+=@('e F0BF FF','gcr $1C00000','db 2D90 L2','db 4E50 L10',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'time-recharged.png')+'"'))
    $commands+=@('e F0BF FF','db F398 L1'); $commands+=$tab; $commands+=$use
    $commands+=@('gcr $80000','db 4E77 L1','db 2D61 L1',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'shield-active.png')+'"'))
    $commands+=@('e F0BF FF','db F398 L1'); $commands+=$tab; $commands+=$use
    $commands+=@('gcr $80000','db 2D70 L1',('e {0:X4} AD 10 D0' -f $fireRead),'gcr $100000',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'bomb-used.png')+'"'),'e 2D91 09','e 4E77 09','e 2D70 09','gcr $100000','db 2D90 L2','db 4E77 L1','db 2D70 L1',('.autotest_saveimage "'+(Join-Path $OutputDirectory 'abilities-nine.png')+'"'),'.logclose','.autotest_exit')
}
$argsList=@('/nosi','/w','/portablealt',('"'+$config+'"'),'/noautoprofile','/hardware','800xl','/memsize','64K','/pal','/nobasic','/nostereo','/cleardevices','/run',('"'+$game+'"'),'/autotest','/debug')
foreach($cmd in $commands){$argsList+=('/debugcmd:"'+$cmd.Replace('"','\"')+'"')}
$started=Get-Date
$p=Start-Process -FilePath $emulator -ArgumentList $argsList -PassThru
$timeout=60000
if ($LongRun -or $CheckSpriteWaves -or $CheckBossActions -or $CheckMeteorEdges -or $DebugKey -eq 9) {$timeout=180000}
if (!$p.WaitForExit($timeout)) {$p.Kill();Remove-Item -LiteralPath $testConfig -Force;throw 'Emulator verification timed out.'}
Remove-Item -LiteralPath $testConfig -Force
if ($p.ExitCode -ne 0) {throw ('Emulator exited with code '+$p.ExitCode)}
foreach ($name in @('direct-start.png','flight.png','flight-later.png')) {
    $capture=Get-Item -LiteralPath (Join-Path $OutputDirectory $name)
    if ($capture.LastWriteTime -lt $started) {throw ('Missing fresh emulator capture: '+$name)}
}
if ((Get-Content -Raw -LiteralPath $log) -match 'Illegal instruction hit') {throw 'Emulator hit an illegal instruction; inspect gameplay.log.'}
if ($CheckBossDesigns) {
    $trace=Get-Content -Raw -LiteralPath $log
    $designs=@([regex]::Matches($trace,'(?im)^2DDA:\s+([0-9A-F]{2})\s+([0-9A-F]{2})') | ForEach-Object {$_.Groups[1].Value+':'+$_.Groups[2].Value})
    if (($designs -join ',') -ne '00:00,C0:C0,40:40,80:80,80:80,40:40,C0:C0,00:00') {throw ('Boss schedules did not reach both framebuffers: '+($designs -join ','))}
}
if ($CheckTitle) {
    $trace=Get-Content -Raw -LiteralPath $log
    $choices=@([regex]::Matches($trace,'(?im)^C0E9:\s+([0-9A-F]{2})') | ForEach-Object {$_.Groups[1].Value})
    if (($choices -join ',') -ne '01,02,00') {throw 'Difficulty menu did not cycle Normal, Hard, Easy.'}
}
if ($CheckBossDefeat) {
    $trace=Get-Content -Raw -LiteralPath $log
    if ($trace -notmatch '(?im)^2DC0: 09 ') {throw 'Boss defeat burst never started.'}
    if ($trace -notmatch '(?im)^1BE0: 01 01 01 01 01 01 01 01') {throw 'Missing eight-shot defeat burst.'}
}
if ($CheckClock) {
    $trace=Get-Content -Raw -LiteralPath $log
    $states=[regex]::Matches($trace,'(?im)^2D90:\s+([0-9A-F]{2}) ([0-9A-F]{2})')
    if ($states.Count -ne 3) {throw 'Missing clock duration samples.'}
    $first=[Convert]::ToInt32($states[0].Groups[1].Value,16)
    $middle=[Convert]::ToInt32($states[1].Groups[1].Value,16)
    if ($first -lt 140 -or $middle -le 0 -or $middle -ge $first -or $states[2].Groups[1].Value -ne '00') {throw 'Clock did not run for three seconds of PAL display time.'}
    foreach ($state in $states) {if ($state.Groups[2].Value -ne '02') {throw 'Clock activation did not spend exactly one charge.'}}
}
if ($CheckPendingSprites -and !$GamePath) {
    $trace=Get-Content -Raw -LiteralPath $log
    $records=[regex]::Matches($trace,'(?im)^74(?:A8|B8):\s+((?:[0-9A-F]{2}\s+){16})')
    if ($records.Count -ne 18) {throw 'Missing pending-sprite framebuffer checks.'}
    foreach ($record in $records) {
        $values=$record.Groups[1].Value.Trim() -split '\s+'
        for ($i=1;$i -lt 16;$i+=2) {
            if ([Convert]::ToInt32($values[$i],16) -ge 128) {throw 'A pending actor was drawn and saved into a framebuffer.'}
        }
    }
    if ($trace -notmatch '(?im)^2D20:\s+00 01\s') {throw 'Ordinary wave did not resume movement after the pending-state check.'}
}
if ($CheckBossMeteorDeath) {
    $trace=Get-Content -Raw -LiteralPath $log
    $deaths=@([regex]::Matches($trace,'(?im)^F398:\s+([0-9A-F]{2})') | ForEach-Object {$_.Groups[1].Value})
    $lives=@([regex]::Matches($trace,'(?im)^4E78:\s+([0-9A-F]{2})') | ForEach-Object {$_.Groups[1].Value})
    if ($deaths.Count -lt 2 -or $deaths[-1] -ne '00' -or $lives[-1] -ne '02') {
        throw 'Meteor collision did not finish respawning with exactly one life spent.'
    }
}
if ($CheckBossMeteorDeath) {
    $hpAddress=if ($DebugKey -eq 6) {'FD0A'} else {'2D22'}
    $expected=if ($DebugKey -eq 6) {'25'} else {'15'}
    if ($trace -notmatch ('(?im)^'+$hpAddress+':\s+'+$expected+'\s')) {
        throw 'Boss health changed during player respawn.'
    }
    $modes=@([regex]::Matches($trace,'(?im)^2D20:\s+([0-9A-F]{2})') | ForEach-Object {$_.Groups[1].Value})
    if ($DebugKey -eq 1 -and ($modes.Count -eq 0 -or $modes[-1] -ne '04')) {
        throw 'Player respawn left the living sub-boss encounter.'
    }
}
if ($CheckBossPerformance) {
    $trace=Get-Content -Raw -LiteralPath $log
    $counts=@([regex]::Matches($trace,'(?im)^2DF0:\s+([0-9A-F]{2})') | ForEach-Object {[Convert]::ToInt32($_.Groups[1].Value,16)})
    if ($counts.Count -ne 8 -or ($counts | Where-Object {$_ -eq 0}).Count -gt 0) {throw 'Missing boss update measurements.'}
    Write-Output ('Boss updates per 1048576 cycles: '+($counts -join ', '))
}
if ($CheckBossExit) {
    $trace=Get-Content -Raw -LiteralPath $log
    $positions=@([regex]::Matches($trace,'(?im)^2D23:\s+([0-9A-F]{2})') | ForEach-Object {[Convert]::ToInt32($_.Groups[1].Value,16)})
    if ($positions.Count -lt 20 -or $positions[-1] -ne 128) {throw 'Boss did not complete its rightward exit.'}
    for ($i=1;$i -lt $positions.Count;$i++) {
        $step=$positions[$i]-$positions[$i-1]
        if ($step -lt 0 -or $step -gt 2) {throw 'Boss exit jumped instead of moving gradually.'}
    }
}
if ($CheckDebugJump -and $DebugKey -eq 1 -and (Get-Content -Raw -LiteralPath $log) -notmatch '(?i)2D20:\s+04') {throw 'Debug shortcut did not enter the skull encounter.'}
if ($CheckBossActions -or $CheckSpriteWaves) {
    $trace=Get-Content -Raw -LiteralPath $log
    foreach ($phase in @('01','02','04','05')) {
        if ($trace -notmatch ('(?im)^2DC0:\s+'+$phase+'\s')) {throw ('Boss action not observed: '+$phase)}
    }
}
if ($CheckDebugJump -and $DebugKey -eq 6 -and (Get-Content -Raw -LiteralPath $log) -notmatch '(?i)2D20:\s+07') {throw 'Debug shortcut did not enter the mixed meteor/enemy encounter.'}
Write-Output ('Altirra exit code: '+$p.ExitCode)

if ($CheckDebugJump -and $DebugKey -eq 7 -and (Get-Content -Raw -LiteralPath $log) -notmatch '(?i)2D20:\s+05') {throw 'Debug shortcut did not enter diagonal meteors.'}

if ($CheckDebugJump -and $DebugKey -eq 8 -and (Get-Content -Raw -LiteralPath $log) -notmatch "(?i)2D20:\s+08") {throw "Debug shortcut did not enter laser razors."}

if ($CheckDebugJump -and $DebugKey -eq 8) {
    $trace=Get-Content -Raw -LiteralPath $log
    foreach ($phase in @('01','02')) {
        if ($trace -notmatch ('(?im)^2DE8:\s+'+$phase+'\s')) {throw ('Laser phase not observed: '+$phase)}
    }
}

if ($CheckWallVariants) {
    $trace=Get-Content -Raw -LiteralPath $log
    foreach ($next in @('01','06','09')) {
        if ($trace -notmatch ('(?im)^2DDC:\s+'+$next+'\s')) {throw ('Wall variation selector did not advance to '+$next)}
    }
}

if ($CheckLaserCleanup -and (Get-Content -Raw -LiteralPath $log) -notmatch '(?im)^2DEC:\s+00\s+00') {throw 'Laser buffers were not both cleaned.'}

if ($CheckAbilities) {
    $abilityTrace=Get-Content -Raw -LiteralPath $log
    foreach ($pattern in @('F24D: 01','2D90: [0-9A-F]{2} 02','2D90: 00 03','4E50: 01','4E50: 02','4E77: 02','2D70: 02')) {
        if ($abilityTrace -notmatch $pattern) {throw "Ability diagnostic missing expected state: $pattern"}
    }
}

if ($CheckDebugJump -and $DebugKey -eq 9) {
    $trace=Get-Content -Raw -LiteralPath $log
    foreach ($pattern in @('(?im)^4E6E: 01 ','(?im)^4E6E: 02 ','(?im)^FB8A: 1B','(?im)^FB8A: 1C','(?im)^FB8A: 1D')) {
        if ($trace -notmatch $pattern) {throw ('Roaming pair did not complete its normal wave transition: '+$pattern)}
    }
}
