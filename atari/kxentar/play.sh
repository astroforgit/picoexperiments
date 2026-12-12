#!/usr/bin/env bash
# Build kxentar.car and open it in Altirra for playing (VBXE on, sound on).
# ./play.sh intro: the opening instead (kxintro.xex, no cartridge).
# Uses its own portable profile in %TEMP%\kxplay; your Altirra settings stay as they are.
# Saved games (the File menu) go to saves/kxsave.atr in D1: (made empty the first time).
set -euo pipefail
cd "$(dirname "$0")"
if [[ ${1:-} == --censored ]]; then
    ./build.sh --censored
else
    ./build.sh
fi
python3 - "$@" <<'PY'
import re, subprocess, sys
from pathlib import Path
sys.path.insert(0, 'tools')
import altirra
wdir = subprocess.run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'],
                      capture_output=True, text=True).stdout.strip() + '\\kxplay'
ldir = Path(subprocess.run(['wslpath', wdir], capture_output=True, text=True).stdout.strip())
ldir.mkdir(parents=True, exist_ok=True)
intro = sys.argv[1:2] == ['intro']
cart_name = 'kxentar-censored.car' if sys.argv[1:2] == ['--censored'] else 'kxentar.car'
(ldir / 'game.car').write_bytes(Path(cart_name).read_bytes())
if intro:
    (ldir / 'intro.xex').write_bytes(Path('kxintro.xex').read_bytes())
(ldir / 'main.lab').write_bytes(Path('gen/main.lab').read_bytes())   # (tools/bugstate.py)
save = Path('saves/kxsave.atr')
if not save.exists():                   # an empty disk: no saves yet
    save.parent.mkdir(exist_ok=True)
    head = bytes([0x96, 0x02, 0x80, 0x16, 0x80, 0x00]) + bytes(10)   # 720 x 128
    save.write_bytes(head + bytes(720 * 128))
save_w = subprocess.run(['wslpath', '-w', str(save.resolve())],
                        capture_output=True, text=True).stdout.strip()
print('Saved games:', save_w)
print('Bug? In Altirra: File > Save State..., save it in', wdir, 'and tell the name.')
print('Load State only in an Altirra started by this run: a state does not bring its')
print('cartridge, and an older cartridge still loaded breaks the game.')
ini = (altirra.REPO / 'atari' / 'babajaga' / 'altirra-standard.ini').read_text()
ini = ini.replace('"Devices" = "[]"', altirra.VBXE)
(ldir / 'altirra.ini').write_text(ini)
emu = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
args = ['/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
        '/memsize', '64K', '/pal', '/nobasic']
args += ['/run', f'"{wdir}\\intro.xex"'] if intro else [
    '/cart', f'"{wdir}\\game.car"', '/bootrw', '/disk', f'"{save_w}"']
q = ','.join("'" + a.replace("'", "''") + "'" for a in args)
subprocess.run(['powershell.exe', '-NoProfile', '-Command',
                f'Start-Process -FilePath "{emu}" -ArgumentList @({q})'])
PY
