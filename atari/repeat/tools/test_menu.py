#!/usr/bin/env python3
"""Menus and controls: title, welcome text, reset program / level, home,
music switch, robot speed, keyboard, and blits that end within the blank."""
from game import Game, LAB, ROOT, STICK
import rules

UP, RIGHT, DOWN, LEFT = STICK
g = Game()
shots = ROOT / 'shots'
shots.mkdir(exist_ok=True)


def eq(what, got, want):
    assert got == want, '%s: got %r, want %r' % (what, got, want)
    print('ok', what)


def key(code):
    g.mem.ram[0x2FC] = code
    g.run_frames(4)


g.press(stick=LEFT)
eq('level wraps to the last', g.peek('level'), 22)
g.press(stick=RIGHT)
eq('and back', g.peek('level'), 0)
g.press(stick=UP), g.press(stick=UP), g.press(stick=UP)
eq('speed x4 at most', g.peek('speed'), 4)
g.press(stick=DOWN), g.press(stick=DOWN), g.press(stick=DOWN)
eq('speed x1 at least', g.peek('speed'), 1)
g.screenshot(shots / 'title.png')
g.press(fire=1), g.run_frames(8)
g.press(stick=UP)
eq('welcome text waits for fire', g.peek('nplan'), 0)
g.press(fire=1), g.run_frames(8)
clean = g.screenshot(None, 1)
g.set_input(stick=DOWN), g.run_frames(20)
eq('held stick gives one command', g.peek('nplan'), 1)
g.set_input(stick=6), g.run_frames(4), g.set_input(), g.run_frames(4)
eq('a diagonal gives none', g.peek('nplan'), 1)
g.press(fire=1), g.run_frames(6)
eq('fire clears an unfinished plan', g.peek('nplan'), 0)
g.plan([2, 2, 1, 1])
g.press(stick=DOWN)
eq('Reset program chosen', (g.peek('sel'), g.peek('nplan')), (1, 4))
g.press(fire=1), g.run_frames(6)
eq('program reset', (g.peek('sel'), g.peek('nplan')), (0, 0))
g.plan([2, 2, 1, 1])
cell = g.peek('rcell')
f = g.frame
g.set_input(consol=6)                       # START
while g.peek('rcell') == cell or g.peek('mt') < 20:
    g.run_frames(1)
print('   first move done after', g.frame - f, 'frames at speed 1')
assert 20 <= g.frame - f <= 28
g.set_input(), g.run_frames(12)
g.screenshot(shots / 'running.png')
g.press(fire=1), g.run_frames(8)
eq('Reset level', (g.peek('rcell'), g.peek('nplan')), (cell, 0))
a, b = clean.crop((0, 0, 320, 38)), g.screenshot(None, 1).crop((0, 0, 320, 38))
eq('header unchanged', a.tobytes() == b.tobytes(), True)
key(15), key(7), key(14), key(6)
eq('cursor keys', list(g.mem.ram[LAB['PLAN']:LAB['PLAN'] + 4]), [2, 1, 0, 3])
g.press(consol=5)
eq('SELECT: music off', (g.peek('muson'), g.pokey[1] & 15, g.pokey[3] & 15), (0, 0, 0))
g.press(consol=5)
eq('SELECT: music on', g.peek('muson'), 255)
g.press(consol=3), g.run_frames(6)
g.press(stick=RIGHT)
eq('OPTION: title', g.peek('level'), 1)
g.press(stick=LEFT)
g.poke('level', 22), g.poke('speed', 4)
g.press(fire=1), g.run_frames(8)
g.plan(rules.solve(rules.LEVELS[22])[0])
g.press(fire=1), g.run_frames(130)
g.screenshot(shots / 'end.png')
g.run_frames(80)
eq('after the last level: level 1', g.peek('level'), 0)

# music: 16th notes per second (105 beats per minute = 7)
p, n = g.peek('mpos'), 0
for _ in range(200):
    g.run_frames(1)
    n += g.peek('mpos') != p
    p = g.peek('mpos')
eq('28 notes in 4 seconds (PAL)', n in (27, 28, 29), True)

# worst list of blits against the PAL blank with 224 lines shown
g.press(consol=3), g.run_frames(6)
worst = 0
real = g.blit_list
def spy():
    global worst
    k = real()
    worst = max(worst, k)
    return k
from rules import LEVELS
lv = max(range(23), key=lambda i: ''.join(LEVELS[i]['map']).count('*'))
g.poke('level', lv)
g.press(fire=1), g.run_frames(12)
g.blit_list = spy
g.run_frames(30)
print('level %d with most saws: %.2f ms of blits per frame' % (lv + 1, worst / 14187.6))
assert worst / 14187.6 < 1.9                # NTSC: 30 lines
print('all ok')
