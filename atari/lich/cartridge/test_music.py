#!/usr/bin/env python3
"""The music of Dusiolek.car: POKEY gets exactly the song while the game switches banks and shows
paintings; every situation has its section; effects borrow voices; OPTION is the switch.
The plain XEX stays as it was, with sound effects only.

    python3 cartridge/test_music.py
"""
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
sys.path[:0] = [str(ROOT / 'tools'), str(REPO / 'makeatarimusic/tools')]
import amusic
import shot
from emu import load_labels
from fastemu import FastAtari

L, M = load_labels(ROOT / 'lich.lab'), load_labels(ROOT / 'cartridge/gen/music.lab')
var = {k.split('.')[-1]: v for k, v in M.items()}
os.chdir(REPO)
song = amusic.Song(ROOT / 'vanilla/music/wyprawa.py')
song.load()
NAMES = [s.name for s in song.sections]
PLACE = 'MUS_LINE', 'MUS_ROW', 'MUS_WAIT', 'MUS_ACC'
a = FastAtari(ROOT / 'lich.xex')
a.boot(ROOT / 'Dusiolek.car')
r = a.mem.ram
get = lambda n, i=0: r[(L[n] if n in L else var[n]) + i]
now = lambda: NAMES[get('NOW')]
heard = lambda f: [(f[2 * v], f[2 * v + 1]) if f[2 * v + 1] & 15 else (0, 0) for v in range(4)]
regs = lambda: heard(a.vregs[0xd0:0xd8])
lent = 0


class Song:
    """The player alone, going along with the game."""
    def __init__(self):
        self.p = amusic.Player(song)
        self.p.call(0x2003, get('NOW'))
        here = tuple(get(k) for k in PLACE)
        for _ in range(9000):
            self.f = self.p.frame()
            if tuple(self.p.mem[self.p.lab[k]] for k in PLACE) == here:
                break
        else:
            raise AssertionError(('no such place in the song', now(), here))
        for _ in range(90):
            a.run_frames(1)
            self.f = self.p.frame()

    def follow(self, n):
        global lent
        for k in range(n):
            a.run_frames(1)
            want = heard(self.p.frame())
            for v in range(4):
                if get('LENT', v):
                    lent += 1
                else:
                    assert regs()[v] == want[v], (now(), 'frame', k, 'voice', v, regs()[v], want[v], hex(a.cpu.pc))


def until(test, limit=3000):
    for _ in range(limit):
        if test():
            return
        a.run_frames(1)
    raise AssertionError(('timed out', now(), {k: get(k) for k in ('STATE', 'PL_WIN', 'MODAL_TOP', 'PHASE', 'FADE_K', 'PLAYING', 'EVENT', 'PL_DEPTH')}, hex(a.cpu.pc)))


until(lambda: get('VB', 1) == 0xd6 and get('FADE_K') == 0 and get('TITLE_T') > 3)
assert now() == 'title'
s = Song()
s.follow(800)
shot.step(a, 'f')                               # the painting of floor 1, while the floor is made
s = Song()
s.follow(20)
assert now() == 'title'
until(lambda: now() == 'game')
for _ in range(12):
    if get('MODAL_TOP') != 255:
        shot.step(a, 'f')
        a.run_frames(30)
s = Song()
for n in range(40):
    r[L['E_HP'] + get('PL')] = 90
    a.set_input(stick=(14, 7, 13, 11)[n // 4 % 4])
    s.follow(20)
    a.set_input()
    s.follow(10)
if not lent:
    r[L['SFX_Q']] = 51
    s.follow(40)
assert lent, 'no sound effect was heard'
for quiet in (True, False):                     # OPTION
    a.vregs[0xcf] = 4
    a.run_frames(4)
    a.vregs[0xcf] = 0
    a.run_frames(60)
    assert (get('MUS_MUTE') == 1) == quiet and (not quiet or regs() == [(0, 0)] * 4)


def stairs_to(depth):
    hero = get('PL')
    while get('MODAL_TOP') != 255:
        shot.step(a, 'f')
        a.run_frames(30)
    a.run_frames(100)
    spot = r[L['TMAP']:L['TMAP'] + 4096].index(game['params']['tile_exit'])
    r[L['PL_DEPTH']], r[L['ST_X']] = depth - 1, 255
    r[L['E_HP'] + hero] = r[L['E_HPMAX'] + hero] = 90
    r[L['E_TX'] + hero], r[L['E_TY'] + hero] = spot % 128, spot // 128
    r[L['PHASE']] = 2
    until(lambda: get('STATE') == 0 and get('FADE_K') == 0)


import json
game = json.loads((ROOT / 'data/game.json').read_text())
stairs_to(6)
assert now() == 'game', ('a painting must not bring the tune of the title', now())
Song().follow(100)
until(lambda: get('STATE') == 1 and get('FADE_K') == 0)
stairs_to(7)
assert now() == 'deep'
Song().follow(150)
until(lambda: get('STATE') == 1 and get('FADE_K') == 0)
a.run_frames(60)
Song().follow(600)
for _ in range(12):                             # whatever talks there
    if get('MODAL_TOP') != 255:
        shot.step(a, 'f')
        a.run_frames(30)
if '--won' in sys.argv:
    r[L['PL_WIN']] = 1
else:
    r[L['E_HP'] + get('PL')], r[L['E_POIS'] + get('PL')] = 1, 9      # the next steps kill
for way in 'rludrlud':
    shot.step(a, way)
    a.run_frames(20)
    if get('MODAL_TOP') != 255 or now() != 'deep':
        break
end = 'won' if '--won' in sys.argv else 'lost'
until(lambda: now() == end)
until(lambda: get('MODAL_TOP') != 255)
a.run_frames(60)
if end == 'won':                                # the epilogue with its paintings
    for _ in range(9):
        shot.step(a, 'f')
        a.run_frames(200)
        assert now() == end
        Song().follow(60)
else:
    a.run_frames(700)
    assert now() == end and not get('MUS_ON') and regs() == [(0, 0)] * 4, 'silence after the last note'
until(lambda: shot.step(a, 'f') or now() == 'title', 60)
a.run_frames(100)
assert get('STATE') == 0
# the XEX: no music, but the effects, and silence after them
a = FastAtari(ROOT / 'lich.xex')
a.boot()
r = a.mem.ram
a.run_frames(200)
assert regs() == [(0, 0)] * 4
r[L['SFX_Q']] = 51
noise = 0
for _ in range(400):
    a.run_frames(1)
    noise += any(v & 15 for v in a.vregs[0xd1:0xd8:2])
assert noise and regs() == [(0, 0)] * 4, noise
print('PASS music, ending', end, '- effects had a voice for', lent, 'frames')
