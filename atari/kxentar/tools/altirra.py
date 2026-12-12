#!/usr/bin/env python3
"""Run kxentar.car in Altirra (Windows, from WSL) with VBXE, muted, driven by
a debugger script.  A portable profile is written to %TEMP%\\kxentar: the
standard settings of atari/babajaga plus the VBXE FX 1.26 device, audio off.
The user's own Altirra profile is not touched.

    python3 tools/altirra.py OUTDIR script.txt     # or script lines on stdin
    KX_CART=path python3 tools/altirra.py ...      # another cartridge image
    KX_DISK=path ...                               # a disk in D1: (read / write; the
                                                   # changed image is copied back)

Script lines:
    wait N            run N PAL frames
    shot NAME         save OUTDIR/NAME.png (Altirra's own screen image)
    poke LABEL VALUE  write a byte (LABEL from gen/main.lab, or a hex address)
    stick DIRS        joystick: any of U D L R and F (fire), '-' = released
    log LABEL N       dump N bytes at LABEL into OUTDIR/debug.log
    raw CMD           any Altirra debugger command

`stick` switches the game's input to dbg_stick/dbg_trig (dbg_on), so runs
are repeatable.  Use `poke skiptitle 1` and `poke startlv N` before the
first wait to start in a level.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
FRAME = 35568          # PAL cycles per frame
VBXE = '"Devices" = "[{\\"tag\\":\\"vbxe\\",\\"params\\":{\\"alt_page\\":false,\\"version\\":126,\\"shared_mem\\":false}}]"'


def labels():
    out = {}
    for line in (ROOT / 'gen' / 'main.lab').read_text().splitlines():
        parts = line.split('\t')
        if len(parts) == 3 and len(parts[1]) == 4:
            out[parts[2].strip().lower()] = int(parts[1], 16)
    return out


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def main():
    args = sys.argv[1:]
    outdir = Path(args[0]).resolve()
    outdir.mkdir(parents=True, exist_ok=True)
    script = Path(args[1]).read_text() if len(args) > 1 else sys.stdin.read()
    lab = labels()
    wdir = run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP']) + '\\kxentar'
    ldir = Path(run(['wslpath', wdir]))
    ldir.mkdir(parents=True, exist_ok=True)
    for f in list(ldir.glob('*.png')) + list(ldir.glob('debug.log')):
        f.unlink()
    import os
    car = Path(os.environ.get('KX_CART', ROOT / 'kxentar.car'))
    (ldir / 'game.car').write_bytes(car.read_bytes())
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
        elif op == 'stick':
            d = a[0] if a else '-'
            v = 0x0F
            for ch, bit in (('U', 1), ('D', 2), ('L', 4), ('R', 8)):
                if ch in d:
                    v &= ~bit
            t = 0 if 'F' in d else 1
            cmds.append(f'e {lab["dbg_on"]:04X} 01 {v:02X} {t:02X}')  # (not yet in kxentar)
        elif op == 'log':
            cmds.append(f'db {addr(a[0]):04X} L{int(a[1], 0):X}')
        elif op == 'raw':
            cmds.append(' '.join(a))
        else:
            raise SystemExit(f'unknown script op {op}')
    cmds += ['.logclose', '.autotest_exit']
    emu = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
    arglist = ['/nosi', '/w', '/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile',
               '/hardware', '800xl', '/memsize', '64K', '/pal', '/nobasic', '/nostereo',
               '/cart', f'"{wdir}\\game.car"', '/autotest', '/debug']
    disk = os.environ.get('KX_DISK')
    if disk:
        (ldir / 'disk.atr').write_bytes(Path(disk).read_bytes())
        arglist += ['/bootrw', '/disk', f'"{wdir}\\disk.atr"']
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
    if disk:
        Path(disk).write_bytes((ldir / 'disk.atr').read_bytes())
    log = ldir / 'debug.log'
    if log.exists():
        (outdir / 'debug.log').write_bytes(log.read_bytes())
    print(f'{len(list(outdir.glob("*.png")))} screenshots in {outdir}')


if __name__ == '__main__':
    main()
