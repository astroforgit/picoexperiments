#!/usr/bin/env python3
"""Power on Dusiolek.car in the headless emulator: loader, title, game.

    python3 cartridge/test_cart.py [--shots]

Three independent parts run at the same time: power-up in bank 0 and in bank
127, and a machine without VBXE, which gets a message.
"""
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
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', k]) for k in ('bank0', 'bank127', 'novbxe')]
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
pal = lambda n: entries[20 * 8192 + n * 512:][:288]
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
# the backpack shows the picture of the chosen thing
shot.step(a, 'f')
a.run_frames(30)
thing = a.mem.ram[game['IT_ID']]
assert 0 < thing < 30 and a.mem.bank >= 128
assert bytes(a.vram[0xcc00:0xd000]) == entries[21 * 8192 + (thing - 1) * 1024:][:1024], 'the picture of the thing'
shot.step(a, 'l')
a.run_frames(30)
assert a.mem.ram[game['MODAL_TOP']] == 255
print('ok thing', thing)
# the end: death or victory box, its picture, then the title with its own colours
r, end = a.mem.ram, 9 if PART == 'bank0' else 10
if end == 9:
    r[game['E_HP'] + r[game['PL']]] = 0
else:
    r[game['PL_WIN']] = 1
shot.step(a, 'r')
until(a, lambda: r[game['MODAL_TOP']] != 255)
a.run_frames(60)
if SHOTS:
    a.screenshot(ROOT / f'shots/cart_box{end}.png', scale=2)
shot.step(a, 'f')
until(a, lambda: r[game['STATE']] == 0 and r[game['FADE_K']] == 0)
shown = {0: 0x00000, 1: 0x04000, 2: 0x30000}[r[game['PREV_BANK']]]
assert bytes(a.vram[shown:shown + 0x4000]) == entries[(end - 1) * 0x4000:][:0x4000] and title_pal() == pal(end), 'the ending'
if SHOTS:
    a.screenshot(ROOT / f'shots/cart_end{end}.png', scale=2)
a.run_frames(100)
assert title_pal() == pal(end), 'the ending stays'
shot.step(a, 'f')
until(a, lambda: title_pal() == pal(0) and r[game['FADE_K']] == 0)
print('ok ending', end)
assert a.mem.ram[game['STATE']] == 0 and title_pal() == pal(0) and a.mem.bank >= 128, 'the title has its colours back'
print('ok playing', PART)
