#!/usr/bin/env python3
"""Design the levels: levels.json from the boards of Repeat, a little changed.

A level is a short plan that repeats.  What makes it hard: how many steps the
plan has, how few plans solve it, how often it must repeat and how often a
block must be used to stay in step (a bump).  GOALS asks for a smooth rise; the
search begins with mirrored boards of Repeat and changes many cells.  New boards 1 and 2 are made
by hand.

    python3 tools/design.py          # list the levels of levels.json
    python3 tools/design.py --make 4 9   # search new boards 4 and 9 again (no number: all)
    python3 tools/design.py --order      # mix old and new levels again
"""
import ctypes
import json
import math
import random
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
FILE = ROOT / 'levels.json'
# level: steps of the plan, solutions (least, most), repeats at least, bumps (least, most), holes at most
GOALS = {
    3: (3, (1, 3), 2.5, (1, 2), 3), 4: (4, (5, 9), 2, (0, 1), 3), 5: (4, (3, 6), 2, (1, 2), 4),
    6: (4, (3, 5), 2.5, (0, 2), 4), 7: (4, (2, 4), 2.5, (1, 3), 4), 8: (4, (2, 3), 2.7, (1, 3), 5),
    9: (4, (1, 2), 3, (2, 4), 5), 10: (5, (4, 8), 2, (0, 2), 5), 11: (5, (3, 6), 2, (1, 3), 5),
    12: (5, (3, 4), 2.5, (1, 3), 6), 13: (5, (2, 3), 2.2, (0, 2), 6), 14: (5, (1, 2), 3, (3, 7), 6),
    15: (5, (1, 2), 3, (3, 6), 6), 16: (5, (1, 1), 2.6, (2, 5), 7), 17: (6, (4, 9), 2, (1, 3), 6),
    18: (6, (3, 6), 2, (2, 5), 6), 19: (6, (2, 5), 2.2, (1, 4), 7), 20: (6, (2, 3), 2.3, (2, 5), 7),
    21: (6, (1, 2), 2.5, (2, 6), 7), 22: (7, (2, 6), 2, (1, 5), 8), 23: (7, (1, 3), 2.5, (2, 7), 8)}
HAND = [                                    # one stair of right and down; a longer stair
    (2, '............'
        '..R...#.....'
        '..#...*.....'
        '....D.......'
        '.*......#...'
        '...#..F.....'
        '....#...#...'
        '............'),
    (3, '............'
        '.R...#......'
        '.......*.#..'
        '.*...D......'
        '...#........'
        '.....*...F..'
        '...#...#....'
        '............')]


def library():
    src = ROOT / 'tools' / 'solve.c'
    out = Path(tempfile.gettempdir()) / f'solve-{src.stat().st_mtime_ns}.so'
    if not out.exists():
        part = out.with_suffix('.part')
        subprocess.run(['gcc', '-O2', '-shared', '-fPIC', '-o', str(part), str(src)], check=True)
        part.replace(out)
    return ctypes.CDLL(str(out))


LIB = None
APART = 16                                  # cells that differ from the board the search began with


def solve(m, k):
    """(solutions, steps, bumps, plan, plans into holes, loops, without repeating), cells of the way"""
    global LIB
    LIB = LIB or library()
    out, path = (ctypes.c_int * 7)(), (ctypes.c_ubyte * 96)()
    LIB.solve(m.encode(), k, out, path)
    return list(out), [i for i in range(96) if path[i]]


def cost(m, old, goal):
    k, (s0, s1), loops, (b0, b1), holes = goal
    (n, steps, bumps, _, _, _, short), way = solve(m, k)
    if not n:
        return 1000 + 2 * (m.count('#') + m.count('*'))     # no way: clear the board
    c = 12 * abs(math.log2(n / min(max(n, s0), s1)))
    c += 10 * max(0, loops - steps / k) + 3 * max(0, steps / k - 4.2)
    c += 6 * (max(0, b0 - bumps) + max(0, bumps - b1)) + 15 * min(short, 3)
    c += 4 * max(0, m.count('*') - holes) + 4 * max(0, 2 - m.count('*')) + 2 * max(0, 4 - m.count('#')) + 2 * max(0, m.count('#') - 8)
    near = {i + d for i in way for d in (-12, 0, 12)} | {i + d for i in way for d in (-1, 1) if (i % 12 + d) in range(12)}
    c += sum(1.0 for i, ch in enumerate(m) if ch == '*' and i not in near)      # a hole far from the way only clutters
    d = sum(a != b for a, b in zip(m, old))     # a new board, not the old one with a new hole
    c += 1.5 * max(0, APART - d) + .15 * d
    return c


def change(m, rnd):
    a = list(m)
    r = rnd.random()
    free = [i for i in range(96) if a[i] == '.']
    if r < .35:                             # something moves to a cell nearby
        i = rnd.choice([i for i in range(96) if a[i] != '.'])
        x, y = i % 12 + rnd.randint(-2, 2), i // 12 + rnd.randint(-2, 2)
        if x in range(12) and y in range(8) and a[y * 12 + x] == '.':
            a[y * 12 + x], a[i] = a[i], '.'
    elif r < .6:
        a[rnd.choice(free)] = rnd.choice('#*')
    else:
        i = rnd.choice([i for i in range(96) if a[i] in '#*'] or free)
        a[i] = rnd.choice(('.', '.', '#', '*'))
    return ''.join(a)


def looks(m, n):
    """How well the street rules can place this board (tools/assets.py)."""
    sys.path.insert(0, str(ROOT / 'tools'))
    import assets
    road, cells, _ = assets.street(m, n, n % 4 in (2, 3))
    lanes, kerb = (road, road + 1), (road - 1, road + 2)
    goal, start = m.index('F') // 12, m.index('R') // 12
    v = 2 * (goal not in lanes and goal > road) + 3 * (start in lanes)
    v += .8 * sum(ch == '#' and i // 12 in lanes for i, ch in enumerate(m)) - .6 * sum(ch == '#' and i // 12 in kerb for i, ch in enumerate(m))
    return v - cells.count(assets.OBSTACLES.index('lamp') + 1)


def search(job):
    n, old, seed = job
    rnd, goal = random.Random(n * 100 + seed), GOALS[n]
    m = old
    c = cost(m, old, goal)
    best, turns = (c, m), 9000 if goal[0] < 6 else 4000 if goal[0] == 6 else 1500
    for i in range(turns):
        t = 6 * (1 - i / turns) + .15
        new = change(m, rnd)
        if new == m:
            continue
        d = cost(new, old, goal)
        if d <= c or rnd.random() < math.exp((c - d) / t):
            m, c = new, d
            if c < best[0]:
                best = c, m
    return n, best[0] + 1.0 * looks(best[1], n), best[0], best[1]


def mirror(m):
    return ''.join(m[r:r + 12][::-1] for r in range(0, 96, 12))


def show(levels):
    for n, lv in enumerate(levels, 1):
        (s, steps, bumps, plan, _, _, short), _ = solve(''.join(lv['map']), lv['moves'])
        k = lv['moves']
        p = ''.join('URDL'[plan >> 2 * (k - 1 - i) & 3] for i in range(k))
        print('%2d (%s): %d steps, %3d solutions of %5d, shortest %-8s %2d moves, %.1f repeats, %d bumps, %d holes%s' % (
            n, lv['name'], k, s, 4 ** k, p, steps, steps / k, bumps, ''.join(lv['map']).count('*'), ', %d without repeating' % short if short else ''))


def order(new, old):
    """The first four levels of Repeat, then new and old in turn, both from easy to hard."""
    def hard(lv):
        n, _, bumps = solve(''.join(lv['map']), lv['moves'])[0][:3]
        return 2 * lv['moves'] - math.log2(n) + .3 * bumps
    names = [('new', n) for n in sorted(range(23), key=lambda n: hard(new[n]))]
    rest = [('old', n) for n in sorted(range(4, 23), key=lambda n: hard(old[n]))]
    turn = [((i + .5) / len(names), a) for i, a in enumerate(names)] + [((i + .6) / len(rest), a) for i, a in enumerate(rest)]
    return ['old %d' % n for n in range(1, 5)] + ['%s %d' % (kind, n + 1) for _, (kind, n) in sorted(turn)]


if __name__ == '__main__':
    args = sys.argv[1:]
    if args:                                # --make [numbers of new boards]; --order
        old = json.loads((ROOT.parent / 'repeat' / 'original' / 'levels.json').read_text())['levels']
        old[21]['moves'] = 8                # see tools/rules.py
        cut = lambda k, m: {'moves': k, 'map': [m[r:r + 12] for r in range(0, 96, 12)]}
        levels = json.loads(FILE.read_text())['levels']
        if '--make' in args:
            library()
            pick = [int(a) for a in args if a.isdigit()] or list(GOALS)
            jobs = [(n, mirror(''.join(old[(n + 7) % 21]['map'])), s) for n in pick for s in range(6 if GOALS[n][0] < 7 else 4)]
            jobs.sort(key=lambda j: -GOALS[j[0]][0])
            found = {}
            with Pool(8) as pool:
                for n, total, c, m in pool.imap_unordered(search, jobs):
                    found[n] = min(found.get(n, (1e9,)), (total, c, m))
            for n in found:
                levels[n - 1] = cut(GOALS[n][0], found[n][2])
            levels[:2] = [cut(k, m) for k, m in HAND]
        FILE.write_text(json.dumps({'order': order(levels, old), 'levels': levels}, indent=1) + '\n')
    import rules
    show(rules.LEVELS)
