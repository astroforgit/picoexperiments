#!/usr/bin/env python3
"""Power on Dusiolek.car in the headless emulator: slideshow, skip, game.

    python3 cartridge/test_cart.py [--shots]

Three independent parts run at the same time: START skips the slideshow,
fire walks through it, and a machine without VBXE gets a message.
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
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', k]) for k in ('start', 'fire', 'novbxe')]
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


intro = load_labels(ROOT / 'intro-slideshow/intro.lab')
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

a = power_on(0 if PART == 'fire' else 127)
vram = (ROOT / 'intro-slideshow/data/vram.bin').read_bytes()
xdl = lambda n: a.vregs[0x41] == n * 32 and a.vregs[0x42] == 0xe0 and a.vregs[0x40] == 1
frames = until(a, lambda: xdl(0))
print(f'ok slideshow after {frames} frames ({frames / 50:.1f} s)')
used = 0x7a000
assert bytes(a.vram[:used]) == vram[:used]
if SHOTS and PART == 'start':
    a.run_frames(300)
    a.screenshot(ROOT / 'shots/cart_intro.png', scale=2)
if PART == 'start':
    a.consol = 6
else:
    for n in range(1, 5):
        a.set_input(trig=1)
        a.run_frames(4)
        a.set_input()
        a.run_frames(4)
        assert xdl(n), n
    a.set_input(trig=1)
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
a.consol = 7
print(f'ok game loaded in {frames} frames')
ram, vr, rset, vset = loaded_game()
bad = [i for i in range(0x2000, 0x10000) if rset[i] and hit[0][0][i] != ram[i]
       and not 0xa000 <= i < 0xbdc0 and not 0xd000 <= i < 0xd800 and i < 0xfffa]
assert not bad, [hex(i) for i in bad[:8]]
assert not [i for i in range(1 << 19) if vset[i] and hit[0][1][i] != vr[i]][:4]
a.run_frames(100)
a.set_input()
a.run_frames(20)
assert a.mem.ram[game['STATE']] == 0, 'a fire button still held must not start the game'
if SHOTS and PART == 'start':
    a.screenshot(ROOT / 'shots/cart_title.png', scale=2)
shot.step(a, 'f')
until(a, lambda: a.mem.ram[game['STATE']] == 1 and a.mem.ram[game['INTRO_ACTIVE']] == 1)
for _ in range(6):
    shot.step(a, '30')
    shot.step(a, 'f')
a.run_frames(30)
assert a.mem.ram[game['MODAL_TOP']] == 255
assert a.mem.bank >= 128
print('ok playing', PART)
