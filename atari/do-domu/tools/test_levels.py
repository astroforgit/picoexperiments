#!/usr/bin/env python3
"""Play every level in the emulator and compare each step with the rules of
Repeat (../repeat/tools/rules.py): a plan that loops, both ways to lose that
the level has, random plans and the shortest solution, then the ending.
Counts the TV frames of every picture too.  Options: --ntsc, level numbers."""
import ctypes
import os
import random
import re
import sys
from itertools import product
from multiprocessing import Pool
from pathlib import Path
from game import Game, LAB, ROOT
sys.path.insert(1, str(ROOT.parent / 'repeat' / 'tools'))
import rules
import assets
from spec import OBSTACLES

PAL = '--ntsc' not in sys.argv
for n, moves in assets.FIX_MOVES.items():
    rules.LEVELS[n - 1]['moves'] = moves


def follow(level, plan, count):
    m = ''.join(level['map'])
    x, y, has, out = m.index('R') % 12, m.index('R') // 12, False, []
    for i in range(count):
        dx, dy = rules.DIRS[plan[i % len(plan)]]
        if 0 <= x + dx < 12 and 0 <= y + dy < 8 and m[(y + dy) * 12 + x + dx] != '#':
            x, y = x + dx, y + dy
        has = has or m[y * 12 + x] == 'D'
        out.append((x, y, has))
    return out


def play(g, plan, limit=30):
    """Type the plan, run it: ('win' | 'hole' | 'fight' | 'loop', trace)"""
    g.plan(plan)
    assert g.peek('nplan') == len(plan) == g.peek('moves'), 'plan not typed'
    assert list(g.mem.ram[LAB['PLAN']:LAB['PLAN'] + len(plan)]) == list(plan), 'wrong plan'
    g.press(fire=1, hold=3, rest=0)
    g.m.stop_pc, trace, end = LAB['STEP_DONE'], [], None
    stop = g.frame + 6000
    while not end and g.frame < stop:
        g.run_frames(1)
        kind = g.peek('tkind')
        if g.m.pc == LAB['STEP_DONE']:
            c = g.peek('rcell')
            assert (c % 12, c // 12) == (g.peek('rcol'), g.peek('rrow'))
            hx = g.peek('hx') + 256 * g.peek('hx', 1)
            assert (hx, g.peek('hy') - 24) in ((16 + 24 * (c % 12), 16 + 24 * (c // 12) - d) for d in (0, 24)), \
                'hero off his cell: %d %d in %d' % (hx, g.peek('hy'), c)
            trace.append((c % 12, c // 12, bool(g.peek('haskeys'))))
            end = 'loop' if len(trace) >= limit else None
        elif not g.peek('running'):
            end = {13: 'hole', 14: 'fight', 16: 'win'}.get(kind)
            c = g.peek('tcell')
            trace.append((c % 12, c // 12, bool(g.peek('haskeys'))))
    g.m.stop_pc = -1
    return end, trace


def check(n):
    try:
        return n, check_level(n)
    except AssertionError as e:
        return n, 'FAILED: %s' % e


def check_level(n):
    level, rnd = rules.LEVELS[n], random.Random(n)
    cells = ''.join(level['map'])
    every = list(product(range(4), repeat=level['moves']))
    rnd.shuffle(every)
    g = Game(PAL)
    g.to_level(n, 3)
    base = next(i for i in range(96) if cells[i] == 'R')
    assert g.peek('rcell') == base
    nobj = g.peek('nobj')
    things = {g.peek('ocol', i) + 12 * g.peek('orow', i): g.peek('okind', i) for i in range(nobj)}
    assert len(things) == nobj
    for i, c in enumerate(cells):
        k = things.get(i, 0)
        assert {'#': 1 <= k <= 12, '*': k in (13, 14), 'D': k == 15, 'F': k == 16}.get(c, k == 0), (i, c, k)

    # the goal is a car on the road and a house elsewhere; lanes are tiles 2-7
    home = g.peek('home')
    tile = lambda i: g.mem.ram[LAB['LEVEL%d' % n] + 6 + 96 + i] % 10
    assert home == (tile(cells.index('F')) not in range(2, 8)), 'house on the road or car beside it'
    for i, k in things.items():
        road, name = tile(i) in range(2, 8), OBSTACLES[k - 1] if k <= len(OBSTACLES) else k
        assert name not in ('roadworks', 'parked', 12) or road, (i, name)
        assert not (name in ('lamp', 'planter', 'hedge', 'trzepak', 'stall', 'crates', 'granny', 'accordion', 'guard') and road), (i, name)
        assert name != 'lamp' or i < 12 or cells[i - 12] == '.', 'lamp hides something'

    def ending(plan):
        end, steps, trace = rules.run(level, plan)
        if end == 'saw':
            x, y, _ = trace[-1]
            end = {13: 'hole', 14: 'fight'}[things[y * 12 + x]]
        return end, trace

    plans, wanted = [], {'loop', 'hole', 'fight'}
    for p in every[:3000]:
        e, t = ending(p)
        if e in wanted and len(t) < 30:
            wanted.discard(e)
            plans.append(p)
    plans += every[:2] + [rules.solve(level)[0]]
    out = []
    for i, p in enumerate(plans):
        want, trace = ending(p)
        if want == 'loop' or len(trace) > 30:
            want, trace = 'loop', follow(level, p, 30)
        if want == 'win' and i < len(plans) - 1:
            continue
        end, got = play(g, p, 30)
        assert (end, got) == (want, trace), 'plan %s: want %s %s, got %s %s' % (p, want, trace, end, got)
        out.append('%s/%d' % (end, len(got)))
        if end == 'loop':
            g.press(fire=1)
        else:
            g.until(lambda: g.peek('panel') == 1, 1200)
            g.run_frames(20)
            if end == 'win':
                assert g.peek('scene') == (1 if home else 2)
                if n == len(rules.LEVELS) - 1:
                    g.press(fire=1)
                    g.until(lambda: g.peek('panel') == 1 and g.peek('scene') == 0, 200)
            g.press(fire=1)
        want_level = (n + 1) % len(rules.LEVELS) if end == 'win' else n
        g.until(lambda: g.peek('panel') == 0 and g.peek('nplan') == 0 and g.peek('level') == want_level, 100)
        g.run_frames(40)
        assert not g.peek('haskeys') and not g.peek('running') and not g.peek('scene') and not g.peek('cop')
    return 'ok ' + ' '.join(out)


if __name__ == '__main__':
    pick = [int(a) - 1 for a in sys.argv[1:] if a.isdigit()] or range(len(rules.LEVELS))
    Game(PAL)                                       # builds the C core once
    bad = 0
    with Pool(max(1, min(8, (os.cpu_count() or 2) * 2 // 3))) as pool:
        for n, msg in pool.imap(check, list(pick), chunksize=1):
            print('level %2d: %s' % (n + 1, msg), flush=True)
            bad += not msg.startswith('ok')
    sys.exit('%d levels failed' % bad if bad else 0)
