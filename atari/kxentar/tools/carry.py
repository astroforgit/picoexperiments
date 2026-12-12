#!/usr/bin/env python3
"""Carry a play save state over to a new build, so play goes on where it
stopped instead of from the start.

    python3 tools/bugstate.py NAME     (first: the state -> gen/bugs/NAME.npz)
    python3 tools/carry.py NAME        -> %TEMP%\\kxplay\\NAME-new.atstate2
                                          (and the Downloads folder)

The state's own build (gen/bugs/NAME.car / .lab) and the new one
(kxentar.car, gen/main.lab) are both booted headless to vm_init, where the
program is in RAM and nothing has run.  Then, from the state:
  - all RAM outside the program ($0800 .. program end) is taken as it is:
    zero page, stacks, VM records, G, buffers;
  - program bytes the game changed (its variables) go to the same label +
    offset in the new build;
  - return addresses on the 6502 stack and the PC go the same way (the
    routine they are in must not have changed much: check the result);
  - VBXE memory as it is, except what the boot loads (fonts), from the new
    build.
A small start-up routine at $0100 sets the cartridge bank, MEMAC and the
palette (pal_cur) again and returns to the PC with the state's registers.
Altirra boots the new cartridge, loads all this and saves the new state.
Before that the result runs headless for a few seconds as a check.
"""
import bisect
import os
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from emu import Atari, load_labels  # noqa: E402

STUB = 0x0100                   # (the bottom of the stack page)
PROG = 0x0800


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def boot_image(car, lab):
    a = Atari(car)
    a.lab = lab
    a.boot_cart()
    vi = lab['VM_INIT']
    for _ in range(20_000_000):
        if a.cpu.pc == vi:
            return bytes(a.mem.ram), a.vram.copy()
        a.step()
    raise SystemExit(f'{car}: vm_init not reached')


class Mapper:
    """old program address -> new one, by the nearest label below it"""

    def __init__(self, old, new, end_old):
        names = {}
        for k, v in old.items():
            if PROG <= v < end_old and k in new:
                names.setdefault(v, k)
        self.addrs = sorted(names)
        self.names = names
        self.new = new

    def __call__(self, addr):
        i = bisect.bisect_right(self.addrs, addr) - 1
        if i < 0:
            raise KeyError(hex(addr))
        base = self.addrs[i]
        name = self.names[base]
        return self.new[name] + addr - base, f'{name}+{addr - base}'


def prog_end(lab):
    return lab['SEQBUF']        # (main RAM program: $0800 .. below SEQBUF)


def convert(name):
    d = np.load(ROOT / 'gen' / 'bugs' / (name + '.npz'))
    old_car, old_lab = Path(str(d['car'])), load_labels(Path(str(d['lab'])))
    new_car, new_lab = ROOT / 'kxentar.car', load_labels(ROOT / 'gen' / 'main.lab')
    ram = bytearray(d['ram'].tobytes())
    vram = d['vram'].copy()
    pc, A, X, Y, S, P = (int(v) for v in d['regs'])
    o_ram, o_vram = boot_image(old_car, old_lab)
    n_ram, n_vram = boot_image(new_car, new_lab)
    end = prog_end(old_lab)
    m = Mapper(old_lab, new_lab, end)

    out = bytearray(ram)
    out[PROG:end] = n_ram[PROG:end]
    out[0xFC00:] = n_ram[0xFC00:]                    # kz decoder, vectors
    for addr in range(PROG, end):                     # the game's variables
        if ram[addr] != o_ram[addr]:
            na, where = m(addr)
            out[na] = ram[addr]
    # the stack: return addresses (to the byte before, after a JSR)
    moved = []
    s = S + 1
    while s < 0xFF:
        ret = ram[0x100 + s] | ram[0x101 + s] << 8
        if PROG + 2 <= ret < end and o_ram[ret - 2] == 0x20:
            na, where = m(ret)
            out[0x100 + s], out[0x101 + s] = na & 255, na >> 8
            moved.append(f'${ret:04X} {where} -> ${na:04X}')
            s += 2
        else:
            s += 1
    if PROG <= pc < end:
        npc, where = m(pc)
        moved.append(f'PC ${pc:04X} {where} -> ${npc:04X}')
        pc = npc
    for line in moved:
        print('  ' + line)
    # overlays: the same addresses (they are not moved, only checked)
    for k, v in old_lab.items():
        if 0x8000 <= v < 0xC000 and new_lab.get(k, v) != v:
            print(f'  warning: overlay label {k} moved ${v:04X} -> ${new_lab[k]:04X}')
            break
    boot_diff = o_vram != n_vram                      # (fonts)
    vram[boot_diff] = n_vram[boot_diff]

    # the start-up routine
    pal = new_lab['PAL_CUR']
    code = [0xA2, S, 0x9A,                            # ldx #S / txs
            0xA5, 0x96, 0x8D, 0x00, 0xD5,             # lda cbank / sta CARTSEL
            0xA9, 0x78, 0x8D, 0x5E, 0xD6,             # MEMAC on, at $7000
            0xA5, 0x84, 0x8D, 0x5F, 0xD6,             # lda vbank
            0xA2, pal & 255, 0xA9, pal >> 8,
            0x20, new_lab['SET_PAL16'] & 255, new_lab['SET_PAL16'] >> 8,
            0xA9, pc >> 8, 0x48, 0xA9, pc & 255, 0x48,  # PC, P: for RTI
            0xA9, P, 0x48,
            0xA9, A, 0xA2, X, 0xA0, Y, 0x40]
    assert S - 6 > len(code), 'the stack is too deep for the start-up routine'
    out[STUB:STUB + len(code)] = bytes(code)
    return out, vram, new_car, new_lab


def check(ram, vram, car, lab):
    a = Atari(car)
    a.lab = lab
    for i in range(0x10000):
        if not 0xD000 <= i < 0xD800:
            a.mem.ram[i] = ram[i]
    a.mem.ram[0xD301] = 0xFE
    a.mem.ram[0xD40E] = 0x40
    a.vram[:] = vram
    a.vregs[0x40] = 0x05
    a.vregs[0x41], a.vregs[0x42], a.vregs[0x43] = 0x00, 0xF0, 0x07
    a.set_input()
    a.cpu.pc = STUB
    a.next_frame = a.cpu.processorCycles + 35568
    a.run_frames(150)
    return a


def main():
    name = sys.argv[1]
    ram, vram, car, lab = convert(name)
    a = check(ram, vram, car, lab)
    shot = ROOT / 'gen' / 'bugs' / (name + '-new.png')
    a.screenshot(shot)
    print(f'headless check: PC ${a.cpu.pc:04X} after 150 frames, screen {shot}')

    temp = run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'])
    work_w = temp + '\\kxentar'
    work = Path(run(['wslpath', work_w]))
    work.mkdir(parents=True, exist_ok=True)
    (work / 'cram.bin').write_bytes(bytes(ram[0:0x8000]))      # (not the cartridge,
    (work / 'cram1.bin').write_bytes(bytes(ram[0xC000:0xD000]))  # nor I/O)
    (work / 'cram2.bin').write_bytes(bytes(ram[0xD800:0x10000]))
    vb = vram.tobytes()                 # (not V_OSSN: the OS's pages as this
    (work / 'cvram.bin').write_bytes(vb[:0x7c000])     # boot left them, for disk
    (work / 'cvram2.bin').write_bytes(vb[0x7c300:])    # saves; src/save.asm)
    st = work / 'carried.atstate2'
    st.unlink(missing_ok=True)
    # boot the new cartridge (the screen set up, the OS off), then load
    # (VBXE memory last: RAM at $7000 may be the MEMAC window)
    script = (f'wait 100\n'
              f'raw .readmem "{work_w}\\cram.bin" 0 L8000\n'
              f'raw .readmem "{work_w}\\cram1.bin" C000 L1000\n'
              f'raw .readmem "{work_w}\\cram2.bin" D800 L2800\n'
              f'raw .readmem "{work_w}\\cvram.bin" v:0 L7C000\n'
              f'raw .readmem "{work_w}\\cvram2.bin" v:7C300 L3D00\n'
              f'raw r pc ${STUB:04X}\n'
              f'raw .savestate "{work_w}\\carried.atstate2"\n')
    env = dict(os.environ, KX_CART=str(car))
    dbg = ROOT / 'gen' / 'bugs' / (name + '-carry.alt')
    subprocess.run([sys.executable, str(ROOT / 'tools' / 'altirra.py'), str(dbg)],
                   input=script, text=True, env=env, check=True)
    if not st.exists():
        sys.exit('Altirra wrote no state: see ' + str(dbg / 'debug.log'))
    play = Path(run(['wslpath', temp + '\\kxplay']))
    play.mkdir(parents=True, exist_ok=True)
    dst = play / (name + '-new.atstate2')
    shutil.copy(st, dst)
    shutil.copy(car, play / 'game.car')
    shutil.copy(ROOT / 'gen' / 'main.lab', play / 'main.lab')
    print('new state:', dst)
    print('Close Altirra, start ./run.sh (the new cartridge), then File > Load State:')
    print('a state does not bring its cartridge.')
    prof = run(['powershell.exe', '-NoProfile', '-Command', '$env:USERPROFILE'])
    down = Path(run(['wslpath', prof + '\\Downloads']))
    if down.is_dir():
        shutil.copy(st, down / (name + '-new.atstate2'))
        print('and:', down / (name + '-new.atstate2'))


if __name__ == '__main__':
    main()
