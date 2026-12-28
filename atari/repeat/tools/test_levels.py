#!/usr/bin/env python3
"""Play every level in the emulator and compare each step with the rules model
(tools/rules.py): the shortest solution, a plan that hits a saw and random
plans.  Levels run in parallel.  Options: --ntsc, level numbers."""
import copy
import os
import random
import sys
from itertools import product
from multiprocessing import Pool
from game import Game, LAB, moves
import rules


BOOTED = None                               # one booted game, copied by every worker


def fresh(n):
    g = copy.deepcopy(BOOTED)
    g.to_level(n)
    return g


def play(g, level, plan, limit=40):
    """Type the plan, start it and follow it: ('win'|'saw'|'loop', trace)"""
    g.plan(plan)
    assert g.peek('nplan') == level['moves'] and list(g.mem.ram[LAB['PLAN']:LAB['PLAN'] + len(plan)]) == list(plan), 'plan not typed'
    g.set_input(trig=1)
    trace, end, started = [], None, False
    stop = g.frame + 1500
    while end is None and g.frame < stop:
        target = g.next_frame
        while g.cpu.processorCycles < target:
            pc = g.cpu.pc
            if pc in (LAB['STEP'], LAB['LOSE'], LAB['WIN']):
                c = g.peek('rcell')
                assert (c % 12, c // 12) == (g.peek('rcol'), g.peek('rrow'))
                assert (g.peek('rx'), g.peek('ry')) == (16 + 20 * (c % 12), 32 + 20 * (c // 12)), 'robot off its cell'
                if started:
                    trace.append((c % 12, c // 12, bool(g.peek('hasdie'))))
                started = True
                end = {LAB['LOSE']: 'saw', LAB['WIN']: 'win'}.get(pc)
                if len(trace) >= limit:
                    end = 'loop'
                if end:
                    g.step()
                    break
            g.step()
        else:
            g.next_frame += 32760
            g.vblank()
            g.set_input()
    return end, trace


def check(job):
    n = job
    level = moves(n)
    rnd = random.Random(n)
    plans = [rules.solve(level)[0]]
    every = list(product(range(4), repeat=level['moves']))
    rnd.shuffle(every)
    plans.append(next(p for p in every if rules.run(level, p)[0] == 'saw'))
    plans.append(next(p for p in every if rules.run(level, p)[0] == 'loop'))
    plans += every[:2]
    out = []
    for i, p in enumerate(reversed(plans)):         # the winning plan comes last
        if i == 0:
            g = fresh(n)
        want, steps, trace = rules.run(level, p)
        if want == 'loop':
            trace = follow(level, p, 40)
        end, got = play(g, level, p)
        if (end, got) != (want, trace):
            return n, 'plan %s: want %s %s, got %s %s' % (p, want, trace, end, got)
        out.append('%s/%d' % (end, len(got)))
        if end == 'loop':
            g.press(fire=1)                         # Reset level
            g.run_frames(8)
        else:
            g.run_frames(100)                       # panel, next level or again
        want_level = (n + 1) % len(rules.LEVELS) if end == 'win' else n
        if g.peek('level') != want_level or g.peek('nplan') or g.peek('hasdie'):
            return n, 'state after %s: level %d' % (end, g.peek('level'))
        if end == 'win' and i < len(plans) - 1:     # a random plan won: come back
            g = fresh(n)
    return n, 'ok ' + ' '.join(out)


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


if __name__ == '__main__':
    pal = '--ntsc' not in sys.argv
    pick = [int(a) - 1 for a in sys.argv[1:] if a.isdigit()] or range(len(rules.LEVELS))
    BOOTED = Game(pal)
    bad = 0
    with Pool(max(1, min(8, (os.cpu_count() or 2) * 2 // 3))) as pool:
        for n, msg in pool.imap(check, list(pick), chunksize=1):
            print('level %2d: %s' % (n + 1, msg), flush=True)
            bad += not msg.startswith('ok')
    sys.exit('%d levels failed' % bad if bad else 0)
