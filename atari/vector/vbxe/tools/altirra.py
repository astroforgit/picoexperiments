#!/usr/bin/env python3
"""Run kosmotronik.car (or GAME) in Altirra (Windows, from WSL) with VBXE, muted, driven by a
debugger script.  A portable profile is written to %TEMP%\\kosmotronik: the
standard settings of atari/babajaga plus the VBXE FX 1.26 device, audio off.
The user's own Altirra profile is not touched.

    [GAME=kosmotronik-demo] python3 tools/altirra.py OUTDIR script.txt     # or script lines on stdin

Script lines:
    wait N            run N PAL frames
    shot NAME         save OUTDIR/NAME.png (Altirra's own screen image)
    poke LABEL VALUE  write a byte (LABEL from gen/kosmotronik.lab, or a hex address)
    key K             (not used here)
    log LABEL N       dump N bytes at LABEL into OUTDIR/debug.log
    raw CMD           any Altirra debugger command

`jump 1` starts a flight, `jump 2` one that flies itself (from stage `practice` + 1).
FRAME is the PAL length; on --ntsc use the same numbers of cycles.
"""
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[2]
FRAME = 35568          # PAL cycles per frame
VBXE = '"Devices" = "[{\\"tag\\":\\"vbxe\\",\\"params\\":{\\"alt_page\\":false,\\"version\\":126,\\"shared_mem\\":false}}]"'


def labels():
    out = {}
    for line in (ROOT / 'gen' / 'kosmotronik.lab').read_text().splitlines():
        parts = line.split('\t')
        if len(parts) == 3 and len(parts[1]) == 4:
            out[parts[2].strip().lower()] = int(parts[1], 16)
    return out


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def main():
    args = [x for x in sys.argv[1:] if x != '--ntsc']
    outdir = Path(args[0]).resolve()
    outdir.mkdir(parents=True, exist_ok=True)
    script = Path(args[1]).read_text() if len(args) > 1 else sys.stdin.read()
    lab = labels()
    wdir = run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP']) + '\\kosmotronik'
    ldir = Path(run(['wslpath', wdir]))
    ldir.mkdir(parents=True, exist_ok=True)
    for f in list(ldir.glob('*.png')) + list(ldir.glob('debug.log')):
        f.unlink()
    game = os.environ.get('GAME', 'kosmotronik.car')
    game += '' if '.' in game else '.xex'
    kind = game[-3:]
    (ldir / ('game.' + kind)).write_bytes((ROOT / game).read_bytes())
    ini = (REPO / 'atari' / 'babajaga' / 'altirra-standard.ini').read_text()
    ini = ini.replace('"Devices" = "[]"', VBXE)
    ini = ini.replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
    ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')       # tests are silent
    ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
    assert 'vbxe' in ini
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
            cmds.append('e 02FC %02X' % {'U': 14, 'D': 15, 'L': 6, 'R': 7, 'F': 33, 'T': 28}[a[0]])
        elif op == 'jump':               # 1 = fire on the title, 2 = a flight that flies itself
            cmds.append(f'e {addr("jumpto"):04X} {int(a[0]):02X}')
        elif op == 'log':
            cmds.append(f'db {addr(a[0]):04X} L{int(a[1], 0):X}')
        elif op == 'raw':
            cmds.append(' '.join(a))
        else:
            raise SystemExit(f'unknown script op {op}')
    cmds += ['.logclose', '.autotest_exit']
    emu = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
    arglist = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile',
               '/hardware', '800xl', '/memsize', '64K', '/ntsc' if '--ntsc' in sys.argv else '/pal', '/nobasic', '/nostereo',
               '/cart' if kind == 'car' else '/run', f'"{wdir}\\game.{kind}"', '/autotest', '/debug']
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
