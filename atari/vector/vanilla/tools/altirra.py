#!/usr/bin/env python3
"""Boot kosmotronik-vanilla.car in Altirra (Windows, from WSL) as a stock 800XL with 64 KB and no
VBXE, muted, with a throw-away profile, and save screenshots.

    python3 tools/altirra.py OUTDIR [--ntsc]
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
labels = lambda: {p[2]: int(p[1], 16) for p in map(str.split, (ROOT / 'gen/kosmo.lab').read_text().splitlines()) if len(p) == 3}

NTSC = '--ntsc' in sys.argv
FRAME = 29868 if NTSC else 35568


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


out = Path(sys.argv[1]).resolve()
out.mkdir(parents=True, exist_ok=True)
wdir = run('powershell.exe', '-NoProfile', '-Command', '$env:TEMP') + '\\kosmotronik-vanilla' + '-ntsc' * NTSC
ldir = Path(run('wslpath', wdir))
ldir.mkdir(parents=True, exist_ok=True)
(ldir / 'game.car').write_bytes((ROOT / 'kosmotronik-vanilla.car').read_bytes())
ini = (ROOT.parents[1] / 'babajaga/altirra-standard.ini').read_text()
ini = ini.replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')
ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
assert 'vbxe' not in ini
(ldir / 'altirra.ini').write_text(ini)
L = {k.upper(): v for k, v in labels().items()}
wait = lambda n: f'gcr ${n * FRAME:X}'
names = ['title', 'early', *(f'f{k}' for k in range(8)), 'late', 'wave']
pic = lambda s: f'.autotest_saveimage "{wdir}\\{s}.png"'
put = lambda n, v: f'e {L[n]:04X} {v:02X}'
cmds = [f'.logopen "{wdir}\\debug.log"', wait(200), pic('title'), put('JUMPTO', 2), wait(60), put('DEMO', 1), put('NOHIT', 1), wait(100), pic('early')]
cmds += [c for k in range(8) for c in (wait(1), pic(f'f{k}'))]
cmds += [wait(300), pic('late'), wait(300), pic('wave'), 'r', '.logclose', '.autotest_exit']
args = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
        '/memsize', '64K', '/ntsc' if NTSC else '/pal', '/nobasic', '/nostereo', '/cart', f'"{wdir}\\game.car"', '/autotest', '/debug']
args += ['/debugcmd:"' + c.replace('"', '\\"') + '"' for c in cmds]
quoted = ','.join("'" + x.replace("'", "''") + "'" for x in args)
(ldir / 'run.ps1').write_text(
    f'$p=Start-Process -FilePath "$env:USERPROFILE\\OneDrive\\Desktop\\atari\\emulator\\Altirra64.exe" -ArgumentList @({quoted}) -PassThru\n'
    "if(!$p.WaitForExit(90000)){$p.Kill(); 'timeout'}\n")
print(run('powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', wdir + '\\run.ps1'))
for name in (*(n + '.png' for n in names), 'debug.log'):
    if (ldir / name).exists():
        (out / name).write_bytes((ldir / name).read_bytes())
        (ldir / name).unlink()
        print('saved', out / name)
