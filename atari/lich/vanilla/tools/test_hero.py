#!/usr/bin/env python3
"""A random walk for about half a minute: in every frame the players must show the living hero, in
the right picture for where he looks, whole, and where he stands.

    python3 tools/test_hero.py SEED [FLOOR]
"""
import random
import sys
import time
import a8
import build

seed, floor = int(sys.argv[1]), int((sys.argv[2:] or ['1'])[0])
a = a8.Atari()
a.start(seed)
random.seed(seed)
if floor > 1:
    a['pl_depth'], a['next_btn'] = floor, 255
    a.call('MAKE_NEW_LEVEL')
    a.run(30)
    a.close()
p, at = a['pl'], build.AT['HERO'] * 8192
rom = (a8.HERE / 'Dusiolek-standard.car').read_bytes()[16:]
pic = [rom[at + n * 32:at + n * 32 + 32] for n in range(2 * build.HERO_N)]
end, frames, sides, wrong = time.time() + 30, 0, [0, 0], 0
while time.time() < end:
    way, hold = random.choice((1, 2, 4, 8)), random.choice((2, 5, 30))
    for k in range(hold + random.choice((3, 40))):
        if a['e_hp', p] < 9:
            a['e_hp', p] = 90
        a.run(1, way if k < hold else 0)
        if a['modal_top'] < 128 or a['vmode']:
            wrong = 0
            continue
        y, left = a['hx_old'], a['e_dir', p] >> 7
        now = bytes(a['pm0', y + i] for i in range(16)) + bytes(a['pm1', y + i] for i in range(16))
        rest = sum(a['pm0', i] | a['pm1', i] for i in range(16, 240) if not y <= i < y + 16)
        good = [pic[left * build.HERO_N + n] for n in range(8, 12)]
        # while the game works out what he sees from a new place the last picture stays
        wrong = 0 if now in good and not rest else wrong + 1
        if wrong > 24:
            sys.exit(f'FAIL seed {seed} frame {a.frame}: picture {a["hero_now"]}, looks left: {left}, y {y}')
        frames += 1
        sides[left] += 1
    if a['modal_top'] < 128:
        a.close()
assert min(sides) > 50, sides
print('PASS hero seed', seed, 'floor', floor, 'frames', frames, 'right/left', sides)
