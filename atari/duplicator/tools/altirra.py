#!/usr/bin/env python3
"""Runs bin/kwantowe-atari.xex in Altirra (Windows, from WSL): plain 64 KB XL without VBXE, muted, with a
profile of its own in %TEMP%.   python3 tools/altirra.py [--ntsc] [--basic] [--xex=FILE] OUTDIR < script

    wait N | shot NAME | poke LABEL VALUE | key K (U D L R, F space, Z undo) | log LABEL N | raw COMMAND
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
FRAME = 29868 if '--ntsc' in sys.argv else 35568          # cycles per frame


def labels():
    out = {}
    for line in (ROOT / 'bin' / 'kwantowe.lab').read_text().splitlines():
        parts = line.split('\t')
        if len(parts) == 3 and len(parts[1]) == 4:
            out[parts[2].strip().lower()] = int(parts[1], 16)
    return out


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def main():
    tv = 'ntsc' if '--ntsc' in sys.argv else 'pal'
    basic = '/basic' if '--basic' in sys.argv else '/nobasic'
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    xex = next((Path(a[6:]) for a in sys.argv if a.startswith('--xex=')), ROOT / 'bin' / 'kwantowe-atari.xex')
    outdir = Path(args[0]).resolve()
    outdir.mkdir(parents=True, exist_ok=True)
    script = Path(args[1]).read_text() if len(args) > 1 else sys.stdin.read()
    lab = labels()
    wdir = run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP']) + '\\kwantowe-' + tv + basic[1:] + outdir.name
    ldir = Path(run(['wslpath', wdir]))
    ldir.mkdir(parents=True, exist_ok=True)
    for f in list(ldir.glob('*.png')) + list(ldir.glob('debug.log')):
        f.unlink()
    (ldir / 'game.xex').write_bytes(xex.read_bytes())
    ini = (REPO / 'atari' / 'babajaga' / 'altirra-standard.ini').read_text()
    ini = ini.replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
    ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')       # tests are silent
    ini = ini.replace('"GTIA: Overscan mode" = 0', '"GTIA: Overscan mode" = 2')     # the whole width, up to the edges
    ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
    (ldir / 'altirra.ini').write_text(ini)

    def addr(name):
        return lab[name.lower()] if name.lower() in lab else int(name, 16)

    cmds = [f'.logopen "{wdir}\\debug.log"']
    for raw in script.splitlines():
        line = raw.split('#')[0].strip()
        if not line:
            continue
        op, *a = line.split()
        if op == 'wait':
            cmds.append(f'gcr ${int(a[0]) * FRAME:X}')
        elif op == 'shot':
            cmds.append(f'.autotest_saveimage "{wdir}\\{a[0]}.png"')
        elif op == 'poke':
            cmds.append(f'e {addr(a[0]):04X} {int(a[1], 0):02X}')
        elif op == 'key':
            cmds.append('e 02FC %02X' % {'U': 14, 'D': 15, 'L': 6, 'R': 7, 'F': 33, 'Z': 23}[a[0]])
        elif op == 'log':
            cmds.append(f'db {addr(a[0]):04X} L{int(a[1], 0):X}')
        elif op == 'raw':
            cmds.append(' '.join(a))
        else:
            raise SystemExit(f'unknown script op {op}')
    cmds += ['.logclose', '.autotest_exit']
    emu = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
    arglist = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile',
               '/hardware', '800xl', '/memsize', '64K', '/' + tv, basic, '/nostereo',
               '/run', f'"{wdir}\\game.xex"', '/autotest', '/debug']
    for c in cmds:
        arglist.append('/debugcmd:"' + c.replace('"', '\\"') + '"')
    quoted = ','.join("'" + x.replace("'", "''") + "'" for x in arglist)
    (ldir / 'run.ps1').write_text(
        f"$p=Start-Process -FilePath \"{emu}\" -ArgumentList @({quoted}) -PassThru\n"
        "if(!$p.WaitForExit(300000)){$p.Kill(); 'timeout'}\n")
    out = subprocess.run(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass',
                          '-File', wdir + '\\run.ps1'], capture_output=True, text=True)
    if out.stdout.strip():
        print(out.stdout.strip())
    for f in ldir.glob('*.png'):
        (outdir / f.name).write_bytes(f.read_bytes())
    log = ldir / 'debug.log'
    if log.exists():
        (outdir / 'debug.log').write_bytes(log.read_bytes())
    print(f'{len(list(outdir.glob("*.png")))} screenshots in {outdir}')


if __name__ == '__main__':
    main()
