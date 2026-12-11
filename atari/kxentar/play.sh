#!/usr/bin/env bash
# Build kxentar.car and open it in Altirra for playing (VBXE on, sound on).
# Uses its own portable profile in %TEMP%\kxplay; your Altirra settings stay as they are.
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
python3 - "$@" <<'PY'
import re, subprocess, sys
from pathlib import Path
sys.path.insert(0, 'tools')
import altirra
wdir = subprocess.run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'],
                      capture_output=True, text=True).stdout.strip() + '\\kxplay'
ldir = Path(subprocess.run(['wslpath', wdir], capture_output=True, text=True).stdout.strip())
ldir.mkdir(parents=True, exist_ok=True)
(ldir / 'game.car').write_bytes(Path('kxentar.car').read_bytes())
ini = (altirra.REPO / 'atari' / 'babajaga' / 'altirra-standard.ini').read_text()
ini = ini.replace('"Devices" = "[]"', altirra.VBXE)
(ldir / 'altirra.ini').write_text(ini)
emu = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
args = ['/portablealt', f'"{wdir}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
        '/memsize', '64K', '/pal', '/nobasic', '/cart', f'"{wdir}\\game.car"']
q = ','.join("'" + a.replace("'", "''") + "'" for a in args)
subprocess.run(['powershell.exe', '-NoProfile', '-Command',
                f'Start-Process -FilePath "{emu}" -ArgumentList @({q})'])
PY
