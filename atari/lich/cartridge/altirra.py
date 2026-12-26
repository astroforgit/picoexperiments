#!/usr/bin/env python3
"""Boot Dusiolek.car in Altirra (Windows, from WSL), muted, with a throw-away
profile, and save screenshots of the title and the game.  Then the hero takes
the stairs to floor 8, opens the menu of the stairs he came by and goes back.

    python3 cartridge/altirra.py OUTDIR
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from emu import load_labels

FRAME = 35568
VBXE = '"Devices" = "[{\\"tag\\":\\"vbxe\\",\\"params\\":{\\"alt_page\\":false,\\"version\\":126,\\"shared_mem\\":false}}]"'


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


out = Path(sys.argv[1]).resolve()
out.mkdir(parents=True, exist_ok=True)
wdir = run('powershell.exe', '-NoProfile', '-Command', '$env:TEMP') + '\\dusiolek'
ldir = Path(run('wslpath', wdir))
ldir.mkdir(parents=True, exist_ok=True)
(ldir / 'game.car').write_bytes((ROOT / 'Dusiolek.car').read_bytes())
ini = (ROOT.parent / 'babajaga/altirra-standard.ini').read_text()
ini = ini.replace('"Devices" = "[]"', VBXE).replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')
ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
assert 'vbxe' in ini
(ldir / 'altirra.ini').write_text(ini)
L = load_labels(ROOT / 'lich.lab')
PAGES = range(8)
wait = lambda n: f'gcr ${n * FRAME:X}'
pic = lambda s: f'.autotest_saveimage "{wdir}\\{s}.png"'
press = f'e {L["NEXT_BTN"]:04X} 05'
cmds = [f'.logopen "{wdir}\\debug.log"', wait(900), pic('title'), press, wait(130), pic('entry'), wait(270)]
for _ in range(len(PAGES)):             # the poem before floor 1
    cmds += [press, wait(30)]
cmds += [wait(60), pic('game'), press, wait(30), pic('backpack'), press.replace(' 05', ' 00'), wait(30)]
hero = f'db(${L["PL"]:X})'
here = f'(${L["TMAP"]:X}+db(${L["E_TY"]:X}+{hero})*128+db(${L["E_TX"]:X}+{hero}))'
onto = lambda tile: [f'e {here} {tile:02X}', f'e {L["ST_X"]:04X} FF', f'e {L["PHASE"]:04X} 02']
cmds += [f'e {L["PL_DEPTH"]:04X} 07', *onto(16), wait(160), pic('entry8'), wait(400), pic('floor8')]
cmds += [*onto(17), wait(60), pic('stairs'), press.replace(' 05', ' 03'), wait(20), press, wait(300), pic('back')]
cmds += ['r', '.logclose', '.autotest_exit']
args = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
        '/memsize', '64K', '/pal', '/nobasic', '/nostereo', '/cart', f'"{wdir}\\game.car"', '/autotest', '/debug']
args += ['/debugcmd:"' + c.replace('"', '\\"') + '"' for c in cmds]
quoted = ','.join("'" + x.replace("'", "''") + "'" for x in args)
(ldir / 'run.ps1').write_text(
    f'$p=Start-Process -FilePath "$env:USERPROFILE\\OneDrive\\Desktop\\atari\\emulator\\Altirra64.exe" -ArgumentList @({quoted}) -PassThru\n'
    "if(!$p.WaitForExit(90000)){$p.Kill(); 'timeout'}\n")
print(run('powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', wdir + '\\run.ps1'))
for name in ('title.png', 'entry.png', 'game.png', 'backpack.png', 'entry8.png', 'floor8.png', 'stairs.png', 'back.png', 'debug.log'):
    if (ldir / name).exists():
        (out / name).write_bytes((ldir / name).read_bytes())
        (ldir / name).unlink()
        print('saved', out / name)
