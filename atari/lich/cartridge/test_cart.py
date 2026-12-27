#!/usr/bin/env python3
"""Power on Dusiolek.car in the headless emulator: loader, title, game.

    python3 cartridge/test_cart.py [--shots]

Five independent parts run at the same time: power-up in bank 0 and in bank 127,
the pictures of floors 8 to 11 in two parts, and a machine without VBXE, which gets a message.
"""
import json
from pathlib import Path
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / 'tools'))
import shot
from emu import Atari, Mem, FRAME_CYCLES, load_labels
from make_cart import loaded_game

if '--part' not in sys.argv:
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', k]) for k in ('bank0', 'bank127', 'late8', 'late10', 'novbxe')]
    if any([j.wait() for j in jobs]):
        raise SystemExit('FAIL')
    print('PASS cartridge')
    raise SystemExit
PART = sys.argv[sys.argv.index('--part') + 1]


class CartMem(Mem):
    """MaxFlash 8 Mbit: $d500+n selects 8K bank n at $a000, $d580+ is off."""
    bank = 127

    def __getitem__(self, addr):
        if 0xa000 <= addr < 0xc000 and self.bank < 128:
            return self.a.rom[self.bank * 8192 + addr - 0xa000]
        if addr >> 8 == 0xd5:
            self.bank = addr & 0xff
        return super().__getitem__(addr)

    def __setitem__(self, addr, value):
        if 0xa000 <= addr < 0xc000 and self.bank < 128:
            return                              # the cartridge covers the RAM
        if addr >> 8 == 0xd5:
            self.bank = addr & 0xff
            return
        super().__setitem__(addr, value)


def power_on(first_bank=127, vbxe=True):
    a = Atari(ROOT / 'lich.xex', vbxe_page=0xD6 if vbxe else 0xDF)
    car = (ROOT / 'Dusiolek.car').read_bytes()
    a.rom = car[16:]
    assert struct.unpack('>4sIII', car[:16]) == (b'CART', 42, sum(a.rom) & 0xffffffff, 0)
    assert len(a.rom) == 1 << 20 and a.rom == (ROOT / 'Dusiolek.rom').read_bytes()
    ram = a.mem.ram
    a.mem = CartMem(a)
    a.mem.ram = ram
    a.cpu.memory = a.mem
    a.mem.bank = first_bank
    a.set_input()
    run, zero, options, init = struct.unpack('<HBBH', a.rom[first_bank * 8192 + 0x1ffa:][:6])
    assert zero == 0 and options == 4
    a.call(init)
    a.cpu.sp = 0xff
    a.cpu.pc = run
    a.next_frame = a.cpu.processorCycles + FRAME_CYCLES
    return a


def until(a, test, limit=600):
    for n in range(0, limit, 4):
        a.run_frames(4)
        if test():
            return n + 4
    raise AssertionError(f'timed out, pc=${a.cpu.pc:04x} bank={a.mem.bank}')


game = load_labels(ROOT / 'lich.lab')
SHOTS = '--shots' in sys.argv
if PART == 'novbxe':
    a = power_on(vbxe=False)
    said = []
    step = a.step

    def spy():
        if a.cpu.pc == 0xE456:
            p = a.mem.ram[0x344] | a.mem.ram[0x345] << 8
            said.append(bytes(a.mem.ram[p:p + a.mem.ram[0x348]]))
        step()
    a.step = spy
    a.run_frames(20)
    assert said and b'VBXE' in said[0], said
    print('ok message without VBXE')
    raise SystemExit

a = power_on(0 if PART == 'bank0' else 127)
# stop at the RUN address: memory must be what the XEX loader leaves
step = a.step
hit = []


def watch():
    if a.cpu.pc == 0x2000 and a.mem.bank >= 128 and not hit:
        hit.append((bytes(a.mem.ram), bytes(a.vram)))
    step()


a.step = watch
frames = until(a, lambda: bool(hit))
a.step = step
print(f'ok game loaded in {frames} frames')
ram, vr, rset, vset = loaded_game()
bad = [i for i in range(0x2000, 0x10000) if rset[i] and hit[0][0][i] != ram[i]
       and i != game['CART_ON'] and not 0xa000 <= i < 0xbdc0 and not 0xd000 <= i < 0xd800 and i < 0xfffa]
assert hit[0][0][game['CART_ON']] == 1
assert not bad, [hex(i) for i in bad[:8]]
assert not [i for i in range(1 << 19) if vset[i] and hit[0][1][i] != vr[i]][:4]
a.set_input(trig=1)
a.run_frames(100)
a.set_input()
a.run_frames(20)
assert a.mem.ram[game['STATE']] == 0, 'a fire button still held must not start the game'
if SHOTS and PART == 'bank0':
    a.screenshot(ROOT / 'shots/cart_title.png', scale=2)
shot.step(a, 'f')
until(a, lambda: a.mem.ram[game['STATE']] == 1)
# the picture of floor 1 with its own colours, then the floor
entries = (ROOT / 'data/entries.bin').read_bytes()
small, entries = entries[:20 * 8192], entries[20 * 8192:]        # small pictures with their colours; the big ones
pal = lambda n: entries[28 * 8192 + n * 512:][:288]
title_pal = lambda: bytes(a.mem.ram[game['TITLE_PAL']:game['TITLE_PAL'] + 288])
until(a, lambda: a.mem.ram[game['STATE']] == 0 and a.mem.ram[game['FADE_K']] == 0)
shown = {0: 0x00000, 1: 0x04000, 2: 0x30000}[a.mem.ram[game['PREV_BANK']]]
assert bytes(a.vram[shown:shown + 0x4000]) == entries[:0x4000] and title_pal() == pal(1), 'the entry picture'
if SHOTS and PART == 'bank0':
    a.screenshot(ROOT / 'shots/cart_entry.png', scale=2)
until(a, lambda: a.mem.ram[game['STATE']] == 1 and a.mem.ram[game['FADE_K']] == 0)
print('ok entry picture')
for _ in range(12):                             # the poem before floor 1
    if a.mem.ram[game['MODAL_TOP']] != 255:
        shot.step(a, 'f')
        a.run_frames(30)
assert a.mem.ram[game['MODAL_TOP']] == 255
assert a.mem.bank >= 128
if PART.startswith('late'):
    # by the stairs to floors 8 to 11: entry picture, lair and the character's portrait
    import lairs as LR
    r, back = a.mem.ram, 0x0100
    drawn = LR.drawn()
    again = {w: n for n, w in LR.SAME.items()}
    data = json.loads((ROOT / 'data/game.json').read_text())
    npc = next(i for i, m in enumerate(data['monsters'], 1) if m.get('role') == 'npc')
    hero = r[game['PL']]
    for floor in range(int(PART[4:]), int(PART[4:]) + 2):
        a.run_frames(100)                       # the banner of the floor before goes first
        spot = r[game['TMAP']:game['TMAP'] + 4096].index(data['params']['tile_exit'])
        r[game['PL_DEPTH']], r[game['ST_X']] = floor - 1, 255
        r[game['E_HP'] + hero] = r[game['E_HPMAX'] + hero] = 90
        r[game['E_TX'] + hero], r[game['E_TY'] + hero] = spot % 128, spot // 128
        r[game['PHASE']] = 2
        until(a, lambda: r[game['STATE']] == 0 and r[game['FADE_K']] == 0)
        shown = {0: 0x00000, 1: 0x04000, 2: 0x30000}[r[game['PREV_BANK']]]
        assert bytes(a.vram[shown:shown + 0x4000]) == entries[(floor - 1) * 0x4000:][:0x4000] and title_pal() == pal(floor), floor
        if SHOTS:
            a.screenshot(ROOT / f'shots/cart_entry{floor}.png', scale=2)
        until(a, lambda: r[game['STATE']] == 1 and r[game['FADE_K']] == 0, 1500)
        a.run_frames(60)
        assert r[game['PL_DEPTH']] == floor
        if SHOTS:
            a.screenshot(ROOT / f'shots/cart_floor{floor}.png', scale=3)
        lair = drawn[floor]
        colours = [bytes(r[game['LAIR_PAL'] + 30 * c:][:30]) for c in range(3)]
        assert list(zip(*colours)) == [tuple(p) for p in lair['lit'][1:] + lair['dark'][1:]], (floor, 'colours')
        for page, add in ((0, 16), (1, 160)):
            for n, _ in LR.targets():
                want, k = lair['tiles'][again.get(n, n)], n % 256
                sheet = ((0x14000, 0x18000), (0x38000, 0x3a000))[n >> 8][page]
                got = [a.vram[sheet + (k // 16 * 8 + y) * 128 + k % 16 * 8 + x] for y in range(8) for x in range(8)]
                assert got == [c and c + add for c in want], (floor, n)
        who = [e for e in r[game['ENT_LIST']:game['ENT_LIST'] + r[game['ENT_N']]] if r[game['E_ID'] + e] == npc]
        if not who:
            print('floor', floor, 'has no character this time')
            continue
        while a.cpu.pc != game['MAIN_LOOP']:
            a.step()
        cpu = a.cpu
        regs = cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p
        r[game['A0']], r[game['A1']] = r[game['E_TX'] + who[0]], r[game['E_TY'] + who[0]]
        r[0x100 + cpu.sp], r[0x100 + cpu.sp - 1] = (back - 1) >> 8, (back - 1) & 255
        cpu.sp -= 2
        cpu.pc = game['INTERACT']
        while cpu.pc != back:
            a.step()
        cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p = regs
        a.run_frames(30)
        assert r[game['MODAL_TOP']] != 255
        assert bytes(a.vram[0xcc00:0xd000]) == small[(96 + floor - 8) * 1024:][:1024], (floor, 'the portrait')
        if SHOTS:
            a.screenshot(ROOT / f'shots/cart_talk{floor}.png', scale=3)
        for _ in range(6):
            if r[game['MODAL_TOP']] != 255:
                shot.step(a, 'f')
                a.run_frames(30)
        assert r[game['MODAL_TOP']] == 255
        print('ok floor', floor)
    raise SystemExit
# the backpack shows the picture of the chosen thing
shot.step(a, 'f')
a.run_frames(30)
thing = a.mem.ram[game['IT_ID']]
assert 0 < thing < 30 and a.mem.bank >= 128
assert bytes(a.vram[0xcc00:0xd000]) == small[(64 + thing) * 1024:][:1024], 'the picture of the thing'
shot.step(a, 'l')
a.run_frames(30)
assert a.mem.ram[game['MODAL_TOP']] == 255
print('ok thing', thing)
# SPACE: a window about each monster in sight, in turn; anything else closes it
r = a.mem.ram
get = lambda name, i=0: r[game[name] + i]
hero = get('PL')
tx, ty = get('E_TX', hero), get('E_TY', hero)
mobs = [e for e in r[game['ENT_LIST']:game['ENT_LIST'] + get('ENT_N')] if e != hero]
mobs.sort(key=lambda e: get('E_FL', e) & 2)        # monsters first; props make up the number
for e in mobs:                                  # away, but for three of them
    r[game['E_TX'] + e] = 0
    r[game['FOG'] + get('E_TY', e) * 128] = 2
lit = [(x, y) for y in range(32) for x in range(1, 128) if get('FOG', y * 128 + x) == 0 and (x, y) != (tx, ty)
       and get('TMAP', y * 128 + x) == 1 and abs(x - tx) < 7 and abs(y - ty) < 7]
lit.sort(key=lambda p: -abs(p[0] - tx) - abs(p[1] - ty))
cast = {mobs[0]: (62, 7, 3), mobs[1]: (24, 45, 45), mobs[2]: (3, 6, 1)}      # kind, max hp, hp
data = json.loads((ROOT / 'data/game.json').read_text())
for (e, (kind, most, hp)), (x, y) in zip(cast.items(), (lit[0], lit[len(lit) // 2], lit[1])):
    for name, v in (('E_TX', x), ('E_TY', y), ('E_ID', kind), ('E_HPMAX', most), ('E_HP', hp), ('E_LOGIC', 6),
                    ('E_PARA', 99), ('E_FL', 0), ('E_NFR', 4), ('E_FBASE', data['monsters'][kind - 1]['anim'] & 255), ('E_PG', data['monsters'][kind - 1]['anim'] >> 8)):
        r[game[name] + e] = v
seen = []
for n in range(4):
    shot.step(a, '_')
    a.run_frames(30)
    e = get('LOOK_E')
    assert get('LOOK_W') == get('MODAL_TOP') + 1 and get('NMODAL') == 1 and e in cast
    kind = cast[e][0]
    assert bytes(a.vram[0xcc00:0xd000]) == small[kind * 1024:][:1024], 'the picture of the monster'
    lines = len(data['monsters'][kind - 1]['abilities']) or 1
    assert r[game['WN_N'] + get('MODAL_TOP')] == 2 + lines
    seen.append(e)
    if SHOTS and PART == 'bank0':
        a.screenshot(ROOT / f'shots/cart_look{n}.png', scale=2)
assert len(set(seen[:3])) == 3 and seen[3] == seen[0], seen
turns = get('E_TX', hero), get('E_TY', hero)
for how in ('f', 'c', 'l', '_l'):
    if how == '_l':
        shot.step(a, '_')
        how = 'l'
    assert get('LOOK_W')
    shot.step(a, how)
    a.run_frames(20)
    assert get('LOOK_W') == 0 and get('MODAL_TOP') == 255 and (get('E_TX', hero), get('E_TY', hero)) == turns, how
    shot.step(a, '_')
    a.run_frames(20)
shot.step(a, 'f')
a.run_frames(20)
for e in cast:
    r[game['E_HP'] + e] = 0
shot.step(a, '_')
a.run_frames(8)
assert get('LOOK_W') == 0 and get('MODAL_TOP') == 255, 'nobody in sight'
shot.step(a, 'f')                               # SPACE also confirms in the other windows
a.run_frames(30)
assert get('MODAL_TOP') != 255
shot.step(a, 'l')
a.run_frames(30)
print('ok look')
# the end: death or victory box, its picture, then the title with its own colours
r, end = a.mem.ram, 13 if PART == 'bank0' else 14
if end == 13:
    r[game['E_HP'] + r[game['PL']]] = 0
else:
    r[game['PL_WIN']] = 1
shot.step(a, 'r')
until(a, lambda: r[game['MODAL_TOP']] != 255)
a.run_frames(60)
if SHOTS:
    a.screenshot(ROOT / f'shots/cart_box{end}.png', scale=2)
shot.step(a, 'f')
if end == 13:
    until(a, lambda: r[game['STATE']] == 0 and r[game['FADE_K']] == 0)
    shown = {0: 0x00000, 1: 0x04000, 2: 0x30000}[r[game['PREV_BANK']]]
    assert bytes(a.vram[shown:shown + 0x4000]) == entries[(end - 1) * 0x4000:][:0x4000] and title_pal() == pal(end), 'the ending'
    if SHOTS:
        a.screenshot(ROOT / f'shots/cart_end{end}.png', scale=2)
    a.run_frames(100)
    assert title_pal() == pal(end), 'the ending stays'
    shot.step(a, 'f')
else:
    base, texts, pals = (game[k]*8192 for k in ('EP_BANK', 'EP_TEXT', 'EP_PALS'))
    for i in range(game['EP_COUNT']):
        kind = r[game['EP_KIND'] + i]
        n = kind & 127
        if kind & 128:                      # a large picture with its own display list and palette 2
            until(a, lambda: r[game['EP_PAGE']] == i and a.vregs[0x43] == 4 and r[game['HI_K']] == 0)
            a.run_frames(6)
            assert (a.vregs[0x41], a.vregs[0x42]) == (0, 0xff)
            assert bytes(a.vram[0x40000:0x50000]) == a.rom[base+n*65536:][:65536], i
            assert bytes(a.palette[2].reshape(-1)) == a.rom[pals+0xa00+n*768:][:768], i
        else:
            until(a, lambda: r[game['EP_PAGE']] == i and a.vregs[0x43] == 0 and r[game['STATE']] == 0 and r[game['FADE_P']] == 0)
            shown = (0,0x4000,0x30000)[r[game['PREV_BANK']]]
            assert bytes(a.vram[shown:shown+16384]) == a.rom[texts+n*16384:][:16384], i
            assert title_pal() == a.rom[pals+n*512:][:288], i
        if SHOTS:
            a.screenshot(ROOT / f'shots/epilogue{i}.png', scale=2)
        a.run_frames(310 if i == 0 else 10)
        assert r[game['EP_PAGE']] == i
        if i == 0:
            a.run_frames(200, lambda f: dict(trig=1))
            a.set_input()
            assert r[game['EP_PAGE']] == 1, "held fire skipped a page"
        else:
            shot.step(a, "f")
until(a, lambda: title_pal() == pal(0) and r[game['FADE_K']] == 0)
print('ok ending', end)
assert a.mem.ram[game['STATE']] == 0 and title_pal() == pal(0) and a.mem.bank >= 128, 'the title has its colours back'
print('ok playing', PART)
