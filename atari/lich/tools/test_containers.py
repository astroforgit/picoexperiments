#!/usr/bin/env python3
"""Break every container natively: each kind stands in a test room, is bumped
twice (with and without an item inside) and must become walkable debris.
Works on a temporary copy, so the real build is not touched.

    python3 tools/test_containers.py [screenshot.png]
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if '--in' not in sys.argv:
    with tempfile.TemporaryDirectory() as t:
        copy = Path(t) / 'atari/lich'
        for d in ('src', 'tools', 'data', 'gen', 'pico'):
            shutil.copytree(ROOT / d, copy / d)
        for f in ('lich.asm', 'build.sh'):
            shutil.copy(ROOT / f, copy / f)
        for f in ('portraits/portraits.png', 'portraits/portraits2.png', 'events/events.png'):
            (copy / 'art-exchange' / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(ROOT / 'art-exchange' / f, copy / 'art-exchange' / f)
        g = json.loads((copy / 'data/game.json').read_text())
        kinds = [i for i, m in enumerate(g['monsters'], 1) if m.get('container') or i == 5]
        rows = [[0] * 128 for _ in range(32)]
        for y in range(8, 17):
            for x in range(8, 21):
                rows[y][x] = 48 if x in (8, 20) or y in (8, 16) else 1
        rows[12][14] = g['params']['tile_start']
        for k, i in enumerate(kinds):
            rows[11 if k < 5 else 13][12 + k % 5] = g['monsters'][i - 1]['code']
        g['floors'] = [{'name': 'boxes', 'tiles': [''.join(f'{v:02x}' for v in r) for r in rows]}]
        g['floor_plan'] = [0] * 15
        (copy / 'data/game.json').write_text(json.dumps(g))
        subprocess.run([sys.executable, 'tools/make_data.py'], cwd=copy, check=True, stdout=subprocess.DEVNULL)
        subprocess.run(['bash', 'build.sh'], cwd=copy, check=True, stdout=subprocess.DEVNULL)
        out = [str(Path(a).resolve()) for a in sys.argv[1:]]
        raise SystemExit(subprocess.run([sys.executable, 'tools/test_containers.py', '--in', *out], cwd=copy).returncode)

sys.path.insert(0, str(ROOT / 'tools'))
import shot
from emu import load_labels

L = load_labels(ROOT / 'lich.lab')
g = json.loads((ROOT / 'data/game.json').read_text())
a = shot.run('80,f,100')
r = a.mem.ram
while r[L['MODAL_TOP']] != 255:
    shot.step(a, 'f')
    shot.step(a, '24')
hero = r[L['PL']]
pic = a.screenshot(scale=4)
boxes = [e for e in r[L['ENT_LIST']:L['ENT_LIST'] + r[L['ENT_N']]] if e != hero]
assert len(boxes) == 9, len(boxes)


def interact(e):
    """interact(hero, box) between two frames, keeping the game's own state."""
    cpu = a.cpu
    regs = cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p
    stack, zp = bytes(r[0x100:0x200]), bytes(r[0x80:0xa8]) + bytes(r[0xac:0x100])
    r[L['A0']], r[L['A1']] = r[L['E_TX'] + e], r[L['E_TY'] + e]
    a.call(L['INTERACT'])
    r[0x100:0x200], r[0x80:0xa8], r[0xac:0x100] = stack, zp[:40], zp[40:]
    cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p = regs
    a.next_frame = cpu.processorCycles + 500
    a.run_frames(2)


for e in boxes:
    kind = r[L['E_ID'] + e]
    m = g['monsters'][kind - 1]
    found = 'chest' if kind == 5 else m['container']
    for item in (True, False):
        r[L['E_FBASE'] + e] = m['anim']
        r[L['E_FL'] + e] = 2 | (0x40 if item else 0)
        for s in range(9):
            r[L['IT_ON'] + s] = 0
        r[L['INV_N']] = 0
        r[L['PL_DEPTH']] = r[L['FL_LEV']] = 4
        interact(e)
        assert r[L['E_FBASE'] + e] == m['anim'] - 1, (m['name'], 'not broken')
        flags = r[L['E_FL'] + e]
        assert flags & 0x20 and bool(flags & 8) == (kind != 5), (m['name'], hex(flags))
        got = g['items'][r[L['IT_ID']] - 1]['found'] if r[L['IT_ON']] else None
        assert got == found if item or kind == 5 else got in (None, 'junk'), (m['name'], item, got)
    print('ok', m['name'], found)
if len(sys.argv) > 2:
    from PIL import Image
    a.run_frames(260)
    after = a.screenshot(scale=4)
    both = Image.new('RGB', (pic.width, pic.height * 2))
    both.paste(pic, (0, 0))
    both.paste(after, (0, pic.height))
    both.save(sys.argv[2])
print('PASS containers')
