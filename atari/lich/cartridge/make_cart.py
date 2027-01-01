#!/usr/bin/env python3
"""Pack the game into Dusiolek.car: a 1 MB AtariMax MaxFlash 8 Mbit cartridge (CART type 42), plus the raw .rom.

    ./cartridge/build.sh          (rebuilds the game and this)

The game's memory image is taken from lich.xex itself: its loader runs in the
headless emulator and everything it writes is stored, so the cartridge always
starts from exactly the state the XEX has when it reaches its RUN address.
"""
from pathlib import Path
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / 'tools'))
from emu import Atari, load_labels
import epilogue
sys.path.insert(0, str(ROOT / 'vanilla/tools'))
from musicbank import player

BANK = 8192


def loaded_game():
    """(ram, vram, written masks) after the XEX loader, before RUN."""
    runs = []
    for fill in (0x00, 0xff):
        a = Atari(ROOT / 'lich.xex')
        a.vram[:] = fill
        for lo, hi in ((0x2000, 0xd000), (0xd800, 0x10000)):
            a.mem.ram[lo:hi] = bytes([fill]) * (hi - lo)
        a.boot()
        assert a.cpu.pc == 0x2000
        runs.append((bytes(a.mem.ram), bytes(a.vram)))
    (r0, v0), (r1, v1) = runs
    return r0, epilogue.victory(v0), [x == y for x, y in zip(r0, r1)], [x == y for x, y in zip(v0, v1)]


class Rom:
    def __init__(self):
        self.data = bytearray(b'\xff' * (128 * BANK))
        self.next = 1                       # bank 0 is the loader

    def vram(self, image, banks):
        """Store 4K VRAM banks; return the (half bank, VRAM bank, count) runs."""
        runs = []
        at = self.next * 2
        for b in banks:
            self.data[at * 4096:(at + 1) * 4096] = image[b * 4096:(b + 1) * 4096]
            if runs and runs[-1][1] + runs[-1][2] == b:
                runs[-1][2] += 1
            else:
                runs.append([at, b, 1])
            at += 1
        self.next = (at + 1) // 2
        return runs

    def pages(self, ram, wanted):
        """Store (source page, RAM page, count) runs; split them at the banks."""
        runs = []
        page = 0
        for src, dst, count in wanted:
            for k in range(count):
                if page == 32:
                    self.next += 1
                    page = 0
                off = self.next * BANK + page * 256
                self.data[off:off + 256] = ram[(src + k) * 256:(src + k + 1) * 256]
                last = runs[-1] if runs else None
                if last and last[0] == self.next and last[1] + last[3] == 0xa0 + page and last[2] + last[3] == dst + k:
                    last[3] += 1
                else:
                    runs.append([self.next, 0xa0 + page, dst + k, 1])
                page += 1
        self.next += 1
        return runs


def music_bank(labels):
    player()
    names = ('snd_t', 'MUSRAM', 'lent', 'mus_req', 'pl_win', 'pl_depth', 'CONSOL')
    home = ROOT / 'vanilla'
    (home / 'gen/vbxe-labels.asm').write_text(''.join(f'{n} = {labels[n.upper()]}\n' for n in names))
    (HERE / 'gen').mkdir(exist_ok=True)
    out = HERE / 'gen/music.bin'
    subprocess.run(['mads', str(HERE / 'music.asm'), f'-o:{out}', f'-t:{HERE / "gen/music.lab"}', f'-i:{home}'], cwd=home, check=True, stdout=subprocess.DEVNULL)
    return out.read_bytes()


def main():
    rom = Rom()
    # ---- the game
    ram, vram, rset, vset = loaded_game()
    labels = load_labels(ROOT / 'lich.lab')
    ram = bytearray(ram)
    ram[labels['CART_ON']] = 1              # the game may look for its entry pictures
    banks = [b for b in range(128) if any(vset[b * 4096:(b + 1) * 4096])]
    game_runs = rom.vram(vram, banks)
    used = [p for p in [*range(0x20, 0xd0), *range(0xd8, 0x100)]
            if any(rset[p * 256:p * 256 + 256]) and not 0xa0 <= p < 0xbd]
    assert all(p < 0xa0 or p in (0xbd, 0xbe, 0xbf) or p >= 0xc9 for p in used), [hex(p) for p in used]
    wanted = []
    for p in used:                          # $bd-$bf wait at $0800: the cartridge covers them
        dst = p - 0xbd + 0x08 if 0xbd <= p < 0xc0 else p
        if wanted and sum(wanted[-1][::2]) == p and wanted[-1][1] + wanted[-1][2] == dst:
            wanted[-1][2] += 1
        else:
            wanted.append([p, dst, 1])
    game_pages = rom.pages(ram, wanted)
    # ---- the entry pictures, the monsters and the things (tools/make_entries.py)
    entries, at = (ROOT / 'data/lairs.bin').read_bytes() + (ROOT / 'data/entries.bin').read_bytes(), labels['LAIR_ROM']
    size = len(entries) // BANK
    assert rom.next <= at and at + size <= 127 and len(entries) == 50 * BANK, 'the pictures do not fit'
    rom.data[at * BANK:at * BANK + len(entries)] = entries
    ep = epilogue.pages()
    start = labels['EP_BANK']
    assert len(ep) == (labels['EP_PALS']+1-start)*BANK
    assert rom.next <= start and start + len(ep)//BANK <= at
    rom.data[start*BANK:start*BANK+len(ep)] = ep
    # ---- the music: a bank that the vertical blank switches in
    music = music_bank(labels)
    at_music = labels['MUS_BANK']
    assert rom.next <= at_music and rom.data[at_music * BANK:(at_music + 1) * BANK] == b'\xff' * BANK, 'the bank of the music is taken'
    rom.data[at_music * BANK:at_music * BANK + len(music)] = music
    # ---- the loader
    out = ['; generated by make_cart.py']
    for name, runs, n in (('game_runs', game_runs, 3), ('game_pages', game_pages, 4)):
        out.append(name)
        for run in runs:
            run = list(run)
            if n == 3:
                run[1] |= 0x80              # the VBXE window is enabled by bit 7
            out.append('        dta ' + ','.join(map(str, run)))
        out.append('        dta ' + ','.join(['0'] * n))
    (HERE / 'gen').mkdir(exist_ok=True)
    (HERE / 'gen/layout.asm').write_text('\n'.join(out) + '\n')
    subprocess.run(['mads', 'cart.asm', '-o:gen/boot.bin', '-l:gen/boot.lst', '-t:gen/boot.lab'],
                   cwd=HERE, check=True, stdout=subprocess.DEVNULL)
    boot = (HERE / 'gen/boot.bin').read_bytes()
    assert boot[0] == 0x60 and len(boot) < BANK - 6
    boot = boot + b'\xff' * (BANK - 6 - len(boot)) + struct.pack('<HBBH', 0xa001, 0, 4, 0xa000)
    assert rom.next <= 127, 'the cartridge is full'
    for b in (0, 127):
        rom.data[b * BANK:(b + 1) * BANK] = boot
    data = bytes(rom.data)
    assert len(data) == 1 << 20
    (ROOT / 'Dusiolek.car').write_bytes(struct.pack('>4sIII', b'CART', 42, sum(data) & 0xffffffff, 0) + data)
    (ROOT / 'Dusiolek.rom').write_bytes(data)
    used = rom.next + size + len(ep)//BANK + 1
    print(f'Dusiolek.car: {used} of 127 banks used, {(127 - used) * 8} KB free')


if __name__ == '__main__':
    main()
