#!/usr/bin/env python3
"""Songs, effects, pause and the M key, seen in the POKEY registers.
test_sound.py MISSION SECTION [--ntsc]"""
import ctypes as C
import re
import sys
from a8 import RIGHT
from bot import Bot
from build import GEN, SONGS

WANT = [[0x28, 0x28], [0x24], [0x25, 0x22, 0x21, 0x28], [0x27, 0x21, 0x20, 0x2B]]       # $E56B


def numbers(name, file):
    text = re.search(rf'^{name}\n((?: +dta .*\n)+)', (GEN / file).read_text(), re.M)[1]
    return [int(v) for line in text.splitlines() for v in line.split('dta')[1].split(',')]


def main(ms, sc):
    a = Bot(ntsc='--ntsc' in sys.argv)
    audc = (C.c_ubyte * 4).in_dll(a.lib, 'POKEY_AUDC')
    audf = (C.c_ubyte * 4).in_dll(a.lib, 'POKEY_AUDF')
    bank, song = numbers('song_bank', 'music-bank0.asm'), numbers('song', 'music-bank0.asm')
    want = WANT[ms][sc] - 0x20
    seen = []
    a.start(ms, sc)
    a.run(60)
    assert a['mus_bk'] == bank[want], 'another song'
    notes, effects = set(), 0
    for _ in range(200):
        a.run(1)
        notes.add(tuple(audf))
        if any(c & 15 for c in audc):
            seen.append(1)
    assert len(seen) > 150 and len(notes) > 20, f'no music: {len(seen)} {len(notes)}'
    hit = 0
    for k in range(200):                                # punches and kicks
        a.run(1, joy=RIGHT if k % 40 < 8 else 0, fire=int(k % 20 in range(8, 12)), shift=int(k % 20 in range(16, 19)))
        hit += a['sfx_p'] + 256 * a['sfx_p+1'] != 0 if 'sfx_p+1' in a.lab else a.mem[a.lab['sfx_p'] + 1] != 0
    assert hit > 5, 'no effect'
    a.run(30)
    a.run(4, start=1)                                   # pause: a sound, then silence
    a.run(90)
    t = a['owed'], a[0x48]
    quiet = []
    for _ in range(60):
        a.run(1)
        quiet.append(any(c & 15 for c in audc))
    assert a[0x48] & 0x20 and not any(quiet), f'pause is not silent: {sum(quiet)} {t}'
    pc = a.shot()
    a.run(4, start=1)
    a.run(60)
    loud = 0
    for _ in range(60):
        a.run(1)
        loud += any(c & 15 for c in audc)
    assert not a[0x48] & 0x20 and loud > 30, f'silent after the pause: {loud}'
    a.run(4, key=0)
    a.input.keychar = ord('m')
    a.run(3)
    a.input.keychar = 0
    a.run(40)
    off = sum(any(c & 15 for c in audc) for _ in range(50) if a.run(1) is None)
    print(f'level {ms}-{sc}: {SONGS[song.index(song[want])]}, {len(notes)} notes, effects in {hit} frames, pause silent, '
          f'M: {"off" if a["music_off"] else "no answer"} ({off} loud frames)')


if __name__ == '__main__':
    main(*(int(v) for v in sys.argv[1:3]))
