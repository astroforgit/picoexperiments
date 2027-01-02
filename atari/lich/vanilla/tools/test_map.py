#!/usr/bin/env python3
"""The map (SELECT or TAB) shows every field as the hero knows it, and the game goes on behind it
as before; the backpack says about each thing what the hero may know, and no more.

    python3 tools/test_map.py [--ntsc] [PICTURES_DIR]
"""
import sys
import a8
import build

args = [x for x in sys.argv[1:] if x != '--ntsc']
to = args[0] + '/' if args else None
a = a8.Atari(ntsc='--ntsc' in sys.argv)
a.start(7)
p = a['pl']
TXT, FOG = a.at('txt'), 0xd800
FONT = {n: c for c, n in ((c, build.plain(c)[0]) for c in 'aąbcćdeęfghijklłmnńoóprsśtuwyzźżABCDEFGHIJKLMNOPRSTUWZŁŻ0123456789.,:()+*-? ')}


def words(at, n=40):
    return ''.join(FONT.get(a.mem[at + i] & 127, '#') for i in range(n)).strip()


def select(tab=False):
    """A push of SELECT, or of TAB."""
    a.input.select, a.input.keychar = not tab, 9 if tab else 0
    a.run(4)
    a.input.select = a.input.keychar = 0
    a.run(12)


def known(x, y):
    fog, tile = a.mem[FOG + y * 128 + x], a.mem[0x800 + y * 128 + x]
    return 0 if fog == 2 or not tile else 2 if tile in (16, 17) else 3 if 48 <= tile < 64 else 1


hint = words(a.at('lines'))
a.run(20)
assert 'SELECT: mapa' in words(a.at('lines')) + hint, words(a.at('lines'))
looked = 0
for floor in (1, 4, 9, 12):
    if floor > 1:
        a['pl_depth'], a['next_btn'] = floor, 255
        a.call('MAKE_NEW_LEVEL')
        a.run(40)
        a.close()
    a.until(lambda m: m['fade_k'] == 0, 200)
    for y in range(32):                                 # as if he had walked about
        for x in range(128):
            if (x // 16 + y // 16 + floor) % 4 and a.mem[FOG + y * 128 + x] == 2:
                a.mem[FOG + y * 128 + x] = 1
    want = [[known(x, y) for x in range(128)] for y in range(32)]
    before = bytes(a.mem[0x800 + i] for i in range(4096)), a['e_tx', p], a['e_ty', p], a['s_time'], a['e_hp', p]
    a.run(3)
    select(tab=floor == 4)
    assert a['vmode'] == 1, f'floor {floor}: no map'
    a.until(lambda m: m['vdma'] != 0, 60)               # the screen stays off until the map is drawn
    assert a['vdma'], f'floor {floor}: the screen stays off'
    bits = [[a.mem[0x8c00 + y * 32 + x // 4] >> 6 - x % 4 * 2 & 3 for x in range(128)] for y in range(32)]
    wrong = [(x, y, want[y][x], bits[y][x], known(x, y)) for y in range(32) for x in range(128) if bits[y][x] != want[y][x]]
    assert not wrong, f'floor {floor}: the map is wrong (x, y, wanted, shown, known now): {len(wrong)} {wrong[:12]} hero {a["e_tx", p], a["e_ty", p]}'
    looked += sum(map(bool, sum(want, [])))
    if to:
        a.shot(f'{to}map{floor}.png', 2)
    first = a['map_o']
    for way, end in ((a8.LEFT, 0), (a8.RIGHT, 12)):
        for n in range(16):
            a.tap(joy=way, hold=3, rest=5)
        assert a['map_o'] == end and a['vmode'] == 1, (a['map_o'], end)
        seen = a['e_tx', p] - 4 * end
        assert a['map_x'] == (48 + 2 * seen if 0 <= seen < 80 else 0)
    if floor % 2:
        a.tap(fire=1, rest=30)
    else:
        select()
        a.run(20)
    assert a['vmode'] == 0 and a['modal_top'] == 255, f'floor {floor}: the map stays'
    after = bytes(a.mem[0x800 + i] for i in range(4096)), a['e_tx', p], a['e_ty', p], a['s_time'], a['e_hp', p]
    assert before == after, 'the game went on behind the map'
    if to:
        a.shot(f'{to}after{floor}.png', 2)
# the key held down opens it only once, and not over a window
a.input.select = 1
a.run(30)
a.tap(fire=1, rest=30)
assert a['vmode'] == 0
a.input.select = 0
a.run(10)
a.tap(fire=1, rest=30)
assert a['modal_top'] != 255
select()
assert a['vmode'] == 0
a.close()
# ---- the backpack: (kind, known, trait, effect, attack, healing, health) -> its line
things = [((2, 16, 1, 1, 1, 0, 0, 0), 'Nikt nie wie, na co to komu.'), ((2, 30, 1, 1, 1, 0, 0, 0), 'Ktoś za tym płacze.'),
          ((0, 3, 0, 2, 1, 0, 5, 0), 'Tajemnica. Użyj, to się okaże.'), ((0, 3, 1, 2, 1, 0, 0, 0), 'Lewizna: wyjdzie ci bokiem.'),
          ((0, 3, 1, 1, 1, 0, 5, 0), 'Leczy: 5'), ((0, 7, 1, 1, 1, 0, 0, 3), 'Zdrowie na zawsze: +3'),
          ((1, 13, 0, 2, 5, 8, 0, 0), 'Tajemnica. Załóż, to się okaże.'), ((1, 13, 1, 1, 1, 8, 0, 0), 'Cios +8'),
          ((1, 13, 1, 1, 5, 12, 0, 0), 'Cios +12 i wysysa'), ((1, 13, 1, 2, 4, 5, 0, 0), 'Cios +5 i kamieni, przyrasta do łapy'),
          (None, '')]
for weapon in (False, True):
    for n, (thing, text) in enumerate(things):
        if weapon and thing and thing[0] == 1 and thing[2] and thing[3] != 2:
            text += ' (w łapie: +10)'
        for i in range(8):
            a['it_on', i] = 0
        if thing:
            kind, name, idf, trait, stat, atk, heal, most = thing
            for k, v in dict(on=1, type=kind, id=name, idf=idf, trait=trait, stat=stat, atk=atk, heal=heal, hpmax=most, eq=0, spr=96).items():
                a['it_' + k, 0] = v
        a['pl_wpn'] = 255
        if weapon:
            for k, v in dict(on=1, type=1, id=10, idf=1, trait=1, stat=1, atk=10, heal=0, hpmax=0, eq=1, spr=100).items():
                a['it_' + k, 1] = v
            a['pl_wpn'] = 1
        a['inv_n'] = int(bool(thing)) + weapon
        a.tap(fire=1, rest=30)
        got = words(TXT + 10 * 40)
        assert got == text, (got, text)
        if weapon:
            a.tap(joy=a8.DOWN, rest=24)
            assert words(TXT + 400) == 'Cios +10', words(TXT + 400)
            a.tap(joy=a8.UP, rest=24)
        if thing and n in (4, 8):
            a.tap(fire=1, rest=20)                      # the small menu leaves the line alone
            assert words(TXT + 400) == text, words(TXT + 400)
            if to:
                a.shot(f'{to}thing{n}{int(weapon)}.png', 2)
        a.close()
assert looked > 2000, looked
print('PASS map', looked, 'fields, things', len(things) * 2)
