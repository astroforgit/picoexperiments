#!/usr/bin/env python3
"""Read the Windows build of Repeat (Unity) and write original/: levels.json,
sprites (PNG), sounds (WAV) and texts.txt.

    python3 tools/extract.py path/to/Repeat_Data

Needs UnityPy (python3 -m pip install UnityPy).  Only needed once.
"""
import functools
import json
import math
import struct
import sys
from pathlib import Path
functools.cache = getattr(functools, 'cache', functools.lru_cache(None))    # Python 3.8
import UnityPy

OUT = Path(__file__).resolve().parents[1] / 'original'


def main():
    data = Path(sys.argv[1])
    env = UnityPy.load(*[str(data / n) for n in ('level0', 'sharedassets0.assets', 'globalgamemanagers.assets')])
    objs = {}
    for o in env.objects:
        objs[o.assets_file.name, o.path_id] = o
    lev = {p: o for (f, p), o in objs.items() if f == 'level0'}
    go = {p: o.read_typetree() for p, o in lev.items() if o.type.name == 'GameObject'}
    tr = {p: o.read_typetree() for p, o in lev.items() if o.type.name in ('Transform', 'RectTransform')}
    t_of = {t['m_GameObject']['m_PathID']: t for t in tr.values()}

    # ---- the PlayerMovement component of the object "Player": levels, spawn
    # points and command counts, in the order of the fields in the class
    player = next(p for p, g in go.items() if g['m_Name'] == 'Player')
    mb = next(o for p, o in lev.items() if o.type.name == 'MonoBehaviour'
              and struct.unpack_from('<q', o.get_raw_data(), 4)[0] == player)
    raw = mb.get_raw_data()
    pos = [32]

    def i32():
        v = struct.unpack_from('<i', raw, pos[0])[0]
        pos[0] += 4
        return v

    def ptr():
        v = struct.unpack_from('<iq', raw, pos[0])
        pos[0] += 12
        return v[1]
    i32()                                   # indexDeplacements
    n = i32()
    pos[0] += 8 * n                         # deplacements
    i32()                                   # DeplacementAModifier
    speed = struct.unpack_from('<f', raw, pos[0])[0]
    pos[0] += 4 + 4 * 4                     # speed, four layer masks
    ptr()                                   # particuleDie
    [ptr() for _ in range(i32())]           # buttonColor
    first = i32()
    levels = [ptr() for _ in range(i32())]
    spawns = [ptr() for _ in range(i32())]
    [ptr() for _ in range(12)]              # DésAReactiver .. loseWin
    counts = [i32() for _ in range(i32())]
    assert first == 1 and len(levels) == len(spawns) == len(counts), (first, len(levels), len(spawns), len(counts))
    print('speed', speed, 'moves', counts)

    def cell(t):                            # level parents are all at 0,0
        q = t['m_LocalPosition']
        c, r = math.floor(q['x'] + 6), math.floor(4 - q['y'])
        off = max(abs(q['x'] + 6 - c - .5), abs(4 - q['y'] - r - .5))
        assert off < .2, ('not on the grid', q)
        assert 0 <= c < 12 and 0 <= r < 8, q
        return c, r
    out = []
    for n, (g, s, m) in enumerate(zip(levels, spawns, counts), 1):
        grid = [['.'] * 12 for _ in range(8)]
        for ch in t_of[g]['m_Children']:
            t = tr[ch['m_PathID']]
            o = go[t['m_GameObject']['m_PathID']]
            if not o['m_IsActive']:
                continue
            sym = {8: '#', 9: 'D', 10: 'F', 11: '*'}[o['m_Layer']]
            c, r = cell(t)
            if grid[r][c] != '.':
                print('level %d: %s and %s share cell %d,%d' % (n, grid[r][c], sym, c, r))
            grid[r][c] = sym
        c, r = cell(tr[s])
        if grid[r][c] != '.':
            print('level %d: robot starts on %s' % (n, grid[r][c]))
        grid[r][c] = 'R'
        out.append({'moves': m, 'map': [''.join(x) for x in grid]})
        print('--', n, go[g]['m_Name'], 'moves', m)
        print('\n'.join(out[-1]['map']))
    OUT.mkdir(exist_ok=True)
    body = ',\n'.join('  ' + json.dumps(l) for l in out)
    (OUT / 'levels.json').write_text('{"levels": [\n%s\n]}\n' % body)

    for (f, p), o in objs.items():
        if o.type.name == 'Sprite':
            d = o.read()
            d.image.save(OUT / (d.m_Name.replace(' ', '_') + '.png'))
        elif o.type.name == 'AudioClip':
            d = o.read()
            for name, b in d.samples.items():
                (OUT / name).write_bytes(b)
        elif o.type.name == 'Font' and f != 'unity default resources':
            d = o.read()
            (OUT / (d.m_Name + '.ttf')).write_bytes(bytes(b & 255 for b in d.m_FontData))


if __name__ == '__main__':
    main()
