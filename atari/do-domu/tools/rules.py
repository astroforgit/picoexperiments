#!/usr/bin/env python3
"""The rules of the game (those of Repeat, see ../repeat/tools/rules.py), read from the original's PlayerMovement class, as a
model for the tests.  Run it to list the shortest solution of every level."""
import json
from itertools import product
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
DIRS = ((0, -1), (1, 0), (0, 1), (-1, 0))     # up right down left = original button numbers


def load():
    """The levels in the order of levels.json: 'new 3' is its own third board, 'old 3' the third
    of Repeat, read from ../repeat/original (not in git).  Every level gets its name."""
    data = json.loads((ROOT / 'levels.json').read_text())
    old = json.loads((ROOT.parent / 'repeat' / 'original' / 'levels.json').read_text())['levels']
    old[21] = dict(old[21], moves=8)            # cannot be won with its 6 steps
    boards = {'new': data['levels'], 'old': old}
    out = []
    for name in data['order']:
        kind, n = name.split()
        out.append({'name': name, 'moves': boards[kind][int(n) - 1]['moves'], 'map': boards[kind][int(n) - 1]['map']})
    return out


LEVELS = load()


def run(level, plan):
    """Play the plan in a loop: ('win' | 'saw' | 'loop', steps, trace)"""
    m = ''.join(level['map'])
    x, y = m.index('R') % 12, m.index('R') // 12
    has, i, seen, trace = False, 0, set(), []
    while True:
        key = (x, y, has, i % len(plan))
        if key in seen:
            return 'loop', i, trace
        seen.add(key)
        dx, dy = DIRS[plan[i % len(plan)]]
        i += 1
        nx, ny = x + dx, y + dy
        if 0 <= nx < 12 and 0 <= ny < 8 and m[ny * 12 + nx] != '#':
            x, y = nx, ny                     # else: bump into it and come back
        c = m[y * 12 + x]
        has = has or c == 'D'
        trace.append((x, y, has))
        if c == '*':
            return 'saw', i, trace
        if has and c == 'F':
            return 'win', i, trace


def solve(level):
    best = None
    for p in product(range(4), repeat=level['moves']):
        r, n, _ = run(level, p)
        if r == 'win' and (best is None or n < best[1]):
            best = p, n
    return best


if __name__ == '__main__':
    for n, l in enumerate(LEVELS, 1):
        s = solve(l)
        print(n, l['name'], l['moves'], s and (''.join('URDL'[d] for d in s[0]), s[1]))
