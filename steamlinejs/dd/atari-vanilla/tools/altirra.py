#!/usr/bin/env python3
"""The cartridge in Altirra (Windows, from WSL) as a stock 800XL with 64 KB and no VBXE: muted, with a
throw-away profile. It starts the game through its own input variables and saves pictures.

    python3 tools/altirra.py OUTDIR [--ntsc] [--modeb]

ALTIRRA: path of Altirra64.exe as PowerShell writes it.
"""
import os
import re
import subprocess
import sys
from pathlib import Path
from a8 import ROOT, labels

NTSC, MODE_B = '--ntsc' in sys.argv, '--modeb' in sys.argv
FRAME = 29868 if NTSC else 35568
EXE = os.environ.get('ALTIRRA', '$env:USERPROFILE\\OneDrive\\Desktop\\atari\\emulator\\Altirra64.exe')
INI = ROOT.parents[2] / 'atari/babajaga/altirra-standard.ini'


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


out = Path(sys.argv[1]).resolve()
out.mkdir(parents=True, exist_ok=True)
wdir = run('powershell.exe', '-NoProfile', '-Command', '$env:TEMP') + '\\dd-vanilla' + '-ntsc' * NTSC + '-b' * MODE_B
ldir = Path(run('wslpath', wdir))
ldir.mkdir(parents=True, exist_ok=True)
(ldir / 'game.car').write_bytes((ROOT / 'Double-Dragon-standard.car').read_bytes())
ini = INI.read_text().replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1'))
assert 'vbxe' not in ini
(ldir / 'altirra.ini').write_text(ini)
L, names = labels(), []


def wait(n):
    return [f'gcr ${n * FRAME:X}']


def pic(s):
    names.append(s)
    return [f'.autotest_saveimage "{wdir}\\{s}.png"']


def put(n, v):
    return [f'e {L[n] if isinstance(n, str) else n:04X} {v:02X}']


press = lambda: put('ti_pulse_f', 3)
cmds = [f'.logopen "{wdir}\\debug.log"'] + wait(250) + pic('title') + press() + wait(70)
if MODE_B:
    cmds += put('ti_pulse_s', 3) + wait(25) + put('ti_pulse_s', 3) + wait(25)
cmds += pic('menu') + press() + wait(450) + pic('start')
if not MODE_B:
    cmds += wait(200)
    for m, s in ((0, 1), (1, 0), (2, 0)):
        cmds += put(0x3D, m) + put(0x3E, s) + put(0x3F, 0) + put(0x47, 8) + wait(400) + pic(f'level-{m}{s}') + wait(1) + pic(f'level-{m}{s}b')
cmds += ['r', '.logclose', '.autotest_exit']
args = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl', '/memsize', '64K',
        '/ntsc' if NTSC else '/pal', '/nobasic', '/nostereo', '/cart', f'"{wdir}\\game.car"', '/autotest', '/debug']
args += ['/debugcmd:"' + c.replace('"', '\\"') + '"' for c in cmds]
quoted = ','.join("'" + x.replace("'", "''") + "'" for x in args)
(ldir / 'run.ps1').write_text(f'$p=Start-Process -FilePath "{EXE}" -ArgumentList @({quoted}) -PassThru\n'
                              "if(!$p.WaitForExit(90000)){$p.Kill(); 'timeout'}\n")
print(run('powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', wdir + '\\run.ps1'))
for name in (*(n + '.png' for n in names), 'debug.log'):
    if (ldir / name).exists():
        (out / name).write_bytes((ldir / name).read_bytes())
        (ldir / name).unlink()
        print('saved', out / name)
