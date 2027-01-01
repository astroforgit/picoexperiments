#!/usr/bin/env python3
"""The music in the game: POKEY gets exactly the song, whatever the game does with the cartridge;
every situation has its section; sound effects borrow voices; OPTION switches the music off.

    python3 tools/test_music.py [--ntsc]
"""
import ctypes as C
import os
import sys
import a8

sys.path.insert(0, str(a8.HERE.parents[2] / 'makeatarimusic/tools'))
import amusic

NTSC = '--ntsc' in sys.argv
os.chdir(a8.HERE.parents[2])
song = amusic.Song(a8.HERE / 'music/wyprawa.py')
song.load()
NAMES = [s.name for s in song.sections]
a = a8.Atari(ntsc=NTSC)
audf, audc = ((C.c_ubyte * 16).in_dll(a.lib, 'POKEY_' + n) for n in ('AUDF', 'AUDC'))
now = lambda: NAMES[a['score.now']] if a['score.now'] < 9 else None
borrowed = lambda v: bool(a['ch_on' if NTSC else 'lent', v])   # (NTSC: 'lent' may be half done, see below)
silent = lambda: not any(audc[v] & 15 for v in range(4))


def regs():
    return [(audf[v], audc[v]) if audc[v] & 15 else (0, 0) for v in range(4)]


def same(name, frames, stick=lambda n: 0):
    """The next frames are those of the section, except for voices lent to effects."""
    p = amusic.Player(song, pal=not NTSC)
    p.call(0x2003, NAMES.index(name))
    place = lambda: tuple(p.mem[p.lab[k]] for k in ('MUS_LINE', 'MUS_ROW', 'MUS_WAIT', 'MUS_ACC'))
    here = tuple(a[f'score.{k}'] for k in ('mus_line', 'mus_row', 'mus_wait', 'mus_acc'))
    for _ in range(9000):
        p.frame()
        if place() == here:
            break
    else:
        raise AssertionError(('no such place in the song', name, here))
    for _ in range(90):                                 # instruments struck before are the same by now
        a.run(1, stick(a.frame))
        f = p.frame()
    # On NTSC the frame may end while the interrupt is still at work, so the game may be seen one
    # frame early or late: each voice must match one of three frames, or be half way between two.
    seen = lambda f: [(f[2 * v], f[2 * v + 1]) if f[2 * v + 1] & 15 else (0, 0) for v in range(4)]
    lent, was, f = 0, [0] * 4, list(f)
    old = f
    new = list(p.frame())
    for n in range(frames):
        a.run(1, stick(a.frame))
        old, f, new = f, new, list(p.frame())
        for v in range(4):
            if borrowed(v) or NTSC and was[v]:
                lent += borrowed(v)
                continue
            good = {seen(f)[v]}
            if NTSC:
                near = old, f, new
                good = {seen(x)[v] for x in near} | {(x[2 * v], y[2 * v + 1]) for x, y in zip(near[1:], near)}
            assert regs()[v] in good, (name, 'frame', n, 'voice', v, regs()[v], good)
        was = [borrowed(v) for v in range(4)]
    return lent


a.until(lambda m: m['vmode'] == 1 and m['fade_k'] == 0 and m['title_t'] > 3, 400)
assert now() == 'title'
same('title', 1500)
a.start(1)
a.run(60)
assert now() == 'game'
hero = a['pl']
ways = (1, 8, 2, 4)


def walk(n):
    a['e_hp', hero] = 90
    return ways[n // 40 % 4] if n % 40 < 30 and a['modal_top'] > 127 else 0


lent = same('game', 2500, walk)
if not lent:                                            # a walk without any noise: one is made
    a['sfx_q'] = 51
    lent = same('game', 60)
assert lent, 'no sound effect was heard'
a.close() if a['modal_top'] < 128 else None
# off and on
for quiet in (True, False):
    a.input.option = 1
    a.run(5)
    a.input.option = 0
    a.run(60)
    assert (a['score.mus_mute'] == 1) == quiet and (not quiet or silent()), 'OPTION'
# a dark floor
a['pl_depth'], a['next_btn'] = 7, 255
a.call('MAKE_NEW_LEVEL')
a.run(30)
assert now() == 'deep'
same('deep', 1200)
# victory, as the game says it
a['pl_win'] = 1
a['mus_req'] = 0xfe
a.run(3)
assert now() == 'won', now()
a.run(1)
a['pl_win'] = 0
a['mus_req'] = 0xfe                                     # (the end of the epilogue)
a.run(3)
assert now() == 'won', now()
a['mus_req'] = 24
a.run(3)
assert now() == 'lost'
a.run(700)
assert not a['score.mus_on'] and silent(), 'silence after the last note'
print('PASS music', 'NTSC' if NTSC else 'PAL', 'effects lent a voice for', lent, 'frames')
