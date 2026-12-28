#!/usr/bin/env python3
"""Menus and controls, the special scenes (also as pictures in shots/), and
the number of TV frames per picture in every level.  Option: --ntsc"""
import sys
from PIL import Image
from game import Game, LAB, ROOT, STICK
import test_levels
import rules

UP, RIGHT, DOWN, LEFT = STICK
PAL = '--ntsc' not in sys.argv
g = Game(PAL)
shots = ROOT / 'shots'
shots.mkdir(exist_ok=True)


def eq(what, got, want):
    assert got == want, '%s: got %r, want %r' % (what, got, want)
    print('ok', what)


def key(code):
    g.mem.ram[0x2FC] = code
    g.run_frames(8)


def strip(name, n, every):
    """n pictures, one after every so many frames, in one file"""
    out = Image.new('RGB', (320 * 4, 240 * -(-n // 4)))
    for i in range(n):
        out.paste(g.screenshot(None, 1).crop((0, 0, 320, 240)), (320 * (i % 4), 240 * (i // 4)))
        g.run_frames(every)
    out.save(shots / (name + '.png'))


g.press(stick=LEFT, rest=20)
eq('level wraps to the last', g.peek('level'), len(rules.LEVELS) - 1)
g.press(stick=RIGHT, rest=20)
eq('and back', g.peek('level'), 0)
for _ in range(3):
    g.press(stick=UP)
eq('speed x3 at most', g.peek('speed'), 3)
for _ in range(3):
    g.press(stick=DOWN)
eq('speed x1 at least', g.peek('speed'), 1)
g.press(fire=1, rest=30)
eq('story text', (g.peek('menu'), g.peek('panel')), (0, 1))
g.press(stick=UP)
eq('it waits for fire', g.peek('nplan'), 0)
g.press(fire=1, rest=20)
g.press(consol=3, rest=30)
g.poke('level', next(n for n in range(len(rules.LEVELS)) if rules.LEVELS[n]['moves'] == 4))
g.press(fire=1, rest=60)                    # a level with four steps, without the story
eq('no story again', (g.peek('panel'), g.peek('moves')), (0, 4))
g.press(stick=DOWN, hold=60)
eq('held stick gives one step', g.peek('nplan'), 1)
g.press(stick=6)
eq('a diagonal gives none', g.peek('nplan'), 1)
g.press(fire=1, rest=20)
eq('fire clears an unfinished plan', g.peek('nplan'), 0)
g.plan([2, 2, 1, 1])
g.press(stick=DOWN)
eq('clearing chosen', (g.peek('selx'), g.peek('nplan')), (1, 4))
g.press(fire=1, rest=20)
eq('plan cleared', g.peek('nplan'), 0)
key(15), key(7), key(14), key(6)
eq('cursor keys', list(g.mem.ram[LAB['PLAN']:LAB['PLAN'] + 4]), [2, 1, 0, 3])
g.press(consol=5)
eq('SELECT: music off', (g.peek('muson'), g.pokey[1] & 15 if hasattr(g, 'pokey') else 0), (0, 0))
g.press(consol=5)
eq('SELECT: music on', g.peek('muson'), 255)
g.press(consol=6, rest=40)
eq('START runs the plan', g.peek('running'), 1)
g.press(fire=1, rest=30)
eq('fire stops the run', (g.peek('running'), g.peek('nplan')), (0, 0))
g.plan([2, 2, 1, 1]), g.press(fire=1, rest=40)
g.press(consol=3, rest=30)
eq('OPTION while running: menu', (g.peek('menu'), g.peek('running')), (1, 0))
key(33)
g.run_frames(20)
eq('space is fire', g.peek('menu'), 0)
key(28)
eq('Esc: menu', g.peek('menu'), 1)


def reach(n, kind, speed=3):
    """level n (0..), a plan with this end, until the end begins"""
    g.poke('level', n), g.poke('speed', speed), g.poke('introd', 1)
    g.press(stick=LEFT, rest=20), g.press(stick=RIGHT, rest=20)
    g.press(fire=1, rest=60)
    level = rules.LEVELS[n]
    if kind == 'win':
        plan = rules.solve(level)[0]
    else:
        from itertools import product
        for plan in product(range(4), repeat=level['moves']):
            end, k, trace = rules.run(level, plan)
            if end == 'saw' and k > 2:
                c = trace[-1][0] + 12 * trace[-1][1]
                it = {g.peek('ocol', i) + 12 * g.peek('orow', i): g.peek('okind', i) for i in range(g.peek('nobj'))}
                if it[c] == kind:
                    break
        else:
            raise AssertionError('no such end in level %d' % (n + 1))
    g.plan(plan)
    g.press(fire=1, hold=3, rest=0)
    g.until(lambda: g.peek('hanim') in (7, 8) or g.peek('goalan') != 255, 3000)


def leave():
    g.until(lambda: g.peek('panel') == 1, 1200)
    g.run_frames(20)
    g.press(fire=1, rest=30)
    g.press(consol=3, rest=30)
    assert g.peek('menu') == 1


def has(kind):
    """the first level from 4 on where a longer way ends like this"""
    for n in range(3, len(rules.LEVELS)):
        cells = g.mem.ram[LAB['LEVEL%d' % n] + 6:][:96]
        from itertools import product
        for p in product(range(4), repeat=rules.LEVELS[n]['moves']):
            end, k, t = rules.run(rules.LEVELS[n], p)
            if end == 'saw' and k > 2 and cells[t[-1][0] + 12 * t[-1][1]] == kind:
                return n


reach(has(13), 13), strip('hole', 8, 14), leave()
reach(has(14), 14), strip('fight', 8, 24), leave()
is_home = [g.mem.ram[LAB['LEVEL%d' % n] + 4] for n in range(len(rules.LEVELS))]
reach(is_home.index(1), 'win'), strip('home', 8, 20), leave()
cars = [n for n in range(len(rules.LEVELS)) if not is_home[n]]
for n in cars:                       # the car stands in many columns
    reach(n, 'win')
    if n == cars[0]:
        strip('car', 12, 32)
    met = None
    while g.peek('panel') == 0:
        g.run_frames(1)
        if g.peek('cop') == 15 and met is None:
            x = g.peek('copx') + 256 * g.peek('copx', 1)
            hx = g.peek('hx') + 256 * g.peek('hx', 1)
            met = abs(x - hx)
    assert n == cars[0] or met is not None and met <= 33, (n, met)
    leave()
print('ok the policeman walks up to every car')

# TV frames per picture (2 = 25 / 30 pictures per second) with everybody walking
slow = 0
for n in range(len(rules.LEVELS)):
    g.poke('level', n), g.poke('speed', 3)
    g.press(stick=LEFT, rest=20), g.press(stick=RIGHT, rest=20)
    g.press(fire=1, rest=30)
    m = g.peek('moves')
    g.plan(next(p for p in __import__('itertools').product(range(4), repeat=m)
                if rules.run(rules.LEVELS[n], p)[0] == 'loop'))
    g.press(fire=1)
    a, f = g.peek('tick') + 256 * g.peek('tick', 1), g.frame
    g.run_frames(1000)
    per = 1000 / ((g.peek('tick') + 256 * g.peek('tick', 1) - a) % 65536)
    slow = max(slow, per)
    g.press(consol=3, rest=30)
print('at most %.3f TV frames per picture' % slow)
assert slow < 2.03, "too slow"
print('all ok')
