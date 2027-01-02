#!/usr/bin/env python3
"""The status line turns red when a third of the health or less is left, damage numbers leave the
colours of a wall alone, the backpack keeps its size on an empty place, and a wounded monster has a
bar as long as its health.

    python3 tools/test_view.py [PICTURES_DIR]
"""
import sys
import a8

to = sys.argv[1] + '/' if len(sys.argv) > 1 else None
a = a8.Atari()
a.start(5)
p = a['pl']
back = lambda: a['shade', 10]                           # (third colour of the set CS_HUD)
for hp, most, want in ((6, 6, 2), (2, 6, 0x22), (3, 6, 2), (30, 90, 0x22), (31, 90, 2), (100, 100, 2), (1, 127, 0x22), (90, 90, 2)):
    a['e_hp', p], a['e_hpmax', p] = hp, most
    a.run(20)
    assert back() == want, (hp, most, hex(back()))
    if to and hp == 2:
        a.shot(to + 'low.png', 2)
# numbers over the hero, with a wall above him and on open floor
x, y = a['e_tx', p], a['e_ty', p]
glyph = (a.lab['bank_glyph'], a.lab['bank_glyph'] + 1)
seen = {True: 0, False: 0}
for wall in (True, False):
    row = a.mem[a.lab['row_lo'] + y - 1] + 256 * a.mem[a.lab['row_hi'] + y - 1]
    keep = [a.mem[row + x + d] for d in (-1, 0, 1)]
    for d in (-1, 0, 1):
        a.mem[row + x + d] = 48 if wall else 1
    for n in range(24):
        for k, v in enumerate((13, 14, 255)):
            a['fl_str', k] = v
        a['fl_on'], a['fl_dly'], a['fl_life'], a['fl_c'], a['fl_e'], a['fl_oyh'] = 1, 0, 40, 8, p, 0
        a.run(1)
        for k in range(a['pc_n'] if n > 11 else 0):     # (the first frames still show the old picture)
            if a['pc_b', k] in glyph:
                seen[wall] += 1
                assert (a['pc_b', k] == glyph[1]) == (not wall) == bool(a['pc_f', k] & 128), (wall, a['pc_b', k])
    if to:
        a.shot(f'{to}number-{"wall" if wall else "floor"}.png', 2)
    for d in (-1, 0, 1):
        a.mem[row + x + d] = keep[d + 1]
assert min(seen.values()) > 3, seen
a['fl_on'] = 0
a.run(30)
# a monster two fields from the hero
PROP = a.lab['f_prop']
foe = next(e for e, *_ in a.entities() if e != p and not a['e_fl', e] & PROP and a['e_hp', e] and a['e_logic', e])
free = [(x + dx, y + dy) for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (2, 1), (1, 2), (2, -1), (1, 0), (0, 1), (-1, 0), (0, -1))
        if not 48 <= a.mem[0x800 + (y + dy) * 128 + x + dx] < 64 and a.mem[0x800 + (y + dy) * 128 + x + dx]
        and a.mem[0xd800 + (y + dy) * 128 + x + dx] == 0 and (x + dx, y + dy) not in [(u, w) for _, _, u, w in a.entities()]]
a.call('DELHASH', foe)
a['e_tx', foe], a['e_ty', foe] = free[0]
a.call('ADDHASH', foe)
a.call('SORT_ENTITIES')


def bars():
    return sorted({a['pc_i', k] - 120 for k in range(a['pc_n']) if a['pc_b', k] == glyph[0] and a['pc_i', k] > 120})


for most in (8, 20, 127):
    for hp in (1, 2, 3, most // 2, most - 1, most):
        a['e_hpmax', foe], a['e_hp', foe] = most, hp
        a.run(20)
        want = [max(1, hp * 8 // most)] if hp < most else []
        assert bars() == want, (hp, most, bars(), want)
        if to and most == 20:
            a.shot(f'{to}bar{hp}.png', 2)
a['e_hp', foe] = a['e_hpmax', foe]
# the backpack
a.tap(fire=1, rest=40)
sizes = []
for n in range(9):
    sizes.append((a['win_top'], a['win_n'], a['win_pic']))
    if to and n in (0, 5):
        a.shot(f'{to}bag{n}.png', 2)
    a.tap(joy=a8.DOWN, rest=12)
assert len(set(sizes)) == 1 and sizes[0][2] == 1, sizes
print('PASS view: status line, numbers', seen, 'bars, backpack', sizes[0])
