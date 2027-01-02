#!/usr/bin/env python3
"""Boot Dusiolek-standard.car in Altirra (Windows, from WSL) as a stock 800XL with 64 KB and no
VBXE, muted, with a throw-away profile, and save screenshots.

    python3 tools/altirra.py OUTDIR [--ntsc]
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from a8 import labels

NTSC = '--ntsc' in sys.argv
FRAME = 29868 if NTSC else 35568


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


out = Path(sys.argv[1]).resolve()
out.mkdir(parents=True, exist_ok=True)
wdir = run('powershell.exe', '-NoProfile', '-Command', '$env:TEMP') + '\\dusiolek-standard' + '-ntsc' * NTSC
ldir = Path(run('wslpath', wdir))
ldir.mkdir(parents=True, exist_ok=True)
(ldir / 'game.car').write_bytes((ROOT / 'Dusiolek-standard.car').read_bytes())
ini = (ROOT.parents[1] / 'babajaga/altirra-standard.ini').read_text()
ini = ini.replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')
ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
assert 'vbxe' not in ini
(ldir / 'altirra.ini').write_text(ini)
L = {k.upper(): v for k, v in labels().items()}
PAGES = range(6)
wait = lambda n: f'gcr ${n * FRAME:X}'
pic = lambda s: f'.autotest_saveimage "{wdir}\\{s}.png"'
press = f'e {L["NEXT_BTN"]:04X} 05'
cmds = [f'.logopen "{wdir}\\debug.log"', wait(400), pic('title'), press, wait(200), pic('entry'), wait(500), pic('intro')]
for _ in range(len(PAGES)):             # the poem before floor 1
    cmds += [press, wait(30)]
cmds += [wait(60), pic('game'), f'e {L["MAP_REQ"]:04X} 01', wait(40), pic('map'), press, wait(40), press, wait(30), pic('backpack'), press.replace(' 05', ' 00'), wait(30)]
hero = f'db(${L["PL"]:X})'
here = f'(${L["TMAP"]:X}+db(${L["E_TY"]:X}+{hero})*128+db(${L["E_TX"]:X}+{hero}))'
onto = lambda tile: [f'e {here} {tile:02X}', f'e {L["ST_X"]:04X} FF', f'e {L["PHASE"]:04X} 02']
cmds += [f'e {L["PL_DEPTH"]:04X} 07', *onto(16), wait(330), pic('entry8'), wait(600), pic('floor8')]
cmds += [*onto(17), wait(60), pic('stairs'), press.replace(' 05', ' 03'), wait(20), press, wait(400), pic('back')]
cmds += [c for k in range(6) for c in (wait(1), pic(f'still{k}'))]
cmds += ['r', '.logclose', '.autotest_exit']
args = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
        '/memsize', '64K', '/ntsc' if NTSC else '/pal', '/nobasic', '/nostereo', '/cart', f'"{wdir}\\game.car"', '/autotest', '/debug']
args += ['/debugcmd:"' + c.replace('"', '\\"') + '"' for c in cmds]
quoted = ','.join("'" + x.replace("'", "''") + "'" for x in args)
(ldir / 'run.ps1').write_text(
    f'$p=Start-Process -FilePath "$env:USERPROFILE\\OneDrive\\Desktop\\atari\\emulator\\Altirra64.exe" -ArgumentList @({quoted}) -PassThru\n'
    "if(!$p.WaitForExit(90000)){$p.Kill(); 'timeout'}\n")
print(run('powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', wdir + '\\run.ps1'))
for name in ('title.png', 'entry.png', 'intro.png', 'game.png', 'map.png', 'backpack.png', 'entry8.png', 'floor8.png', 'stairs.png', 'back.png', *(f'still{k}.png' for k in range(6)), 'debug.log'):
    if (ldir / name).exists():
        (out / name).write_bytes((ldir / name).read_bytes())
        (ldir / name).unlink()
        print('saved', out / name)
