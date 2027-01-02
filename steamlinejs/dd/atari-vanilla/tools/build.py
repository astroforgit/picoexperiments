#!/usr/bin/env python3
"""Build Double-Dragon-standard.car: the NES game on a stock Atari XL/XE.

Uses the translated banks in ../atari-full/gen (run ../atari-full/build.sh once).
AtariMax 1 MB: 128 banks of 8 KB at $A000. Bank 0 and 127 start; see BANK_* in
main() for the others.
"""
from pathlib import Path
import json
import os
import re
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import gfx  # noqa: E402
import meta  # noqa: E402

GEN, FULL = ROOT / 'gen', gfx.FULL
OUT = ROOT / 'Double-Dragon-standard.car'
BANK = 8192
B = dict(BANK_START=1, PRG_LOW=2, PRG_HIGH=3, BANK_RAM=16, BANK_SYS=21, BANK_SFX=22, BANK_MUS=23,
         BANK_META=25, BANK_BG=32, BANK_SPR=40)
TAIL = bytes([0x60, 0x8d, 0x00, 0xd5, 0x4c, 0x00, 0xa0])    # $bfe0: rts; $bfe1: bank 0, start
TAIL += b'\xff' * (26 - len(TAIL)) + struct.pack('<HBBH', 0xbfe1, 0, 4, 0xbfe0)
# the songs of the commands $20-$2B
SONGS = 'TITLE HIDEOUT CLIFFS ENDING FACTORY FOREST MISSION FORTRESS STREET OVER CLEAR BOSS'.split()

# Instructions of bank 7 that read the lower half of a PRG bank: address,
# bytes there, and what replaces them (a call; the displaced instructions run
# in a small routine where the site is too short for a plain call).
FAR_ZP = {0xC282: '21 c900', 0xC289: '21 c900', 0xC2A9: '21 8d400a', 0xC2AF: '21 0a', 0xC2CB: '21 8508',
          0xC2D6: '21 200010', 0xC3D8: '21 200010', 0xC68D: '06 8521', 0xC692: '06 8522', 0xC698: '21 9d2805',
          0xC6B9: '06 8521', 0xC6BE: '06 8522', 0xC6D6: '21 9d2805', 0xC83D: '06 8521', 0xC842: '06 8522',
          0xC79F: '21 9d2805', 0xC88D: '21 8da806', 0xCA69: '06 8521', 0xCA6E: '06 8522', 0xCA8B: '23& 0517',
          0xCADB: '06 8521', 0xCAE0: '06 8522', 0xCAE6: '21 9d2805'}
FAR_ABS = {0xC276: '8000x', 0xC27B: '8001x', 0xC632: '8000y', 0xC63A: '8001y', 0xC668: '8000y', 0xC66D: '8001y',
           0xC6A7: '8000y', 0xC6AC: '8001y', 0xC82F: '8000x', 0xC834: '8001x', 0xC928: '8002x', 0xC92D: '8003x',
           0xCA14: '8002x', 0xCA19: '8003x', 0xCA1E: '8000x', 0xCA23: '8001x'}


def mads(src, out, *more):
    r = subprocess.run([os.environ.get('MADS', 'mads'), src, f'-o:../gen/{out}', *more], cwd=ROOT / 'src',
                       capture_output=True, text=True)
    if r.returncode or 'ERROR' in r.stdout:
        sys.exit(f'{src}:\n{r.stdout[-3000:]}{r.stderr[-2000:]}')
    for line in r.stdout.splitlines():
        if ' end ' in line:
            print('  ' + line)
    return (GEN / out).read_bytes()


def labels(name):
    out = {}
    for line in (GEN / name).read_text(errors='ignore').splitlines():
        part = line.split()
        if len(part) == 3:
            out[part[2].upper()] = int(part[1], 16)
    return out


def rows(name, values):
    values = list(values)
    return ''.join((f'{name}\n' if i == 0 else '') + '        dta ' + ','.join(map(str, values[i:i + 20])) + '\n'
                   for i in range(0, len(values), 20))


def far_sites():
    """gen/far-sites.asm and the patches {address: bytes or label}."""
    text, patches = [], {}
    for at, what in FAR_ZP.items():
        zp, rest = what.split()
        rest = bytes.fromhex(rest)
        name = f'fs_{at:04x}'
        text.append(name)
        if zp.endswith('&'):
            zp = zp[:-1]
            text.append('        pha\n'
                        f'        jsr far_{zp}z\n        sta fa_t\n        pla\n        and fa_t')
            old = bytes([0x31, int(zp, 16)]) + rest
        else:
            text.append(f'        jsr far_{zp}z')
            old = bytes([0xB1, int(zp, 16)]) + rest
        if rest[0] == 0x20:
            text.append(f'        jmp ${rest[2]:02x}{rest[1]:02x}')
        else:
            text.append('        dta ' + ','.join(f'${b:02x}' for b in rest) + '\n        rts')
        patches[at] = old, name
    for at, what in FAR_ABS.items():
        op = {'x': 0xBD, 'y': 0xB9}[what[4]]
        patches[at] = bytes([op, int(what[2:4], 16), int(what[:2], 16)]), f'far_{what}'
    (GEN / 'far-sites.asm').write_text('\n'.join(text) + '\n')
    return patches


def music():
    """gen/player.asm and two sets of songs, each with the patterns it needs."""
    s = (FULL.parents[2] / 'makeatarimusic/player/player.asm').read_text()
    line = 'MUS_POKEY = $d200'
    assert s.count(line) == 1
    s = s.replace(line, '; MUS_POKEY: see src/mus.asm')
    at = s.index('mus_on    dta 0')
    names, off = [], 0
    for name, values in re.findall(r'^(mus_\w+) +dta ([\d,]+)', s[at:], re.M):
        names.append(f'{name} = MUSRAM+{off}')
        off += values.count(',') + 1
    assert off <= 40
    (GEN / 'player.asm').write_text(s[:at] + '\n'.join(names) + '\n')
    song = (FULL / 'music/ddmusic.asm').read_text()
    nums = lambda label: [int(v) for l in re.search(rf'^{label}\n((?: dta .*\n)+)', song, re.M)[1].splitlines()
                          for v in l[5:].split(',')]
    first, end, tracks = nums('mus_first'), nums('mus_end'), [nums(f'mus_l{i}') for i in range(4)]
    head, *parts = re.split(r'^(mus_p\d+)\n', song, flags=re.M)
    body = dict(zip(parts[::2], parts[1::2]))
    assert head.count('mus_plo') == 1 and len(body) > 90
    uses = [{f'mus_p{t[k]}' for t in tracks for k in range(first[i], end[i])} for i in range(len(SONGS))]
    number = {n: int(re.search(rf'^MUS_{n} = (\d+)', song, re.M)[1]) for n in SONGS}
    size = {k: sum(l.count(',') + 1 for l in v.splitlines() if 'dta' in l) for k, v in body.items()}
    total, share, mine = sum(size.values()), [set(), set()], {}
    for n in sorted(SONGS, key=lambda n: -sum(size[p] for p in uses[number[n]])):
        k = min((0, 1), key=lambda k: sum(size[p] for p in share[k] | uses[number[n]]))
        share[k] |= uses[number[n]]
        mine[n] = k
    table = rows('song_bank', [B['BANK_MUS'] + mine[n] for n in SONGS]) + rows('song', [number[n] for n in SONGS])
    for k in (0, 1):
        pats = ''.join(f'{p}\n{t}' if p in share[k] else f'{p} = $ffff\n' for p, t in body.items())
        (GEN / f'music-bank{k}.asm').write_text(table + head + pats + "        icl '../gen/player.asm'\n")
    return share


def effects():
    data = {int(k): v for k, v in json.loads((ROOT / 'data/effects.json').read_text()).items()}
    text = rows('prio', [data[i]['priority'] for i in range(1, 32)])
    text += 'lo\n' + ''.join(f'        dta <e{i}\n' for i in range(1, 32)) + 'hi\n'
    text += ''.join(f'        dta >e{i}\n' for i in range(1, 32))
    for i in range(1, 32):
        code, last, run = [], None, 0
        for f in data[i]['frames'] + [None]:
            if f == last and run < 126:
                run += 1
                continue
            if run:
                code.append(128 + run)
            run, last = 0, f
            if f:
                code.append(sum((v is not None) << c for c, v in enumerate(f)))
                code += [b for v in f if v for b in v]
        text += rows(f'e{i}', code + [255])
    (GEN / 'effects.asm').write_text(text)


def export():
    """gen/ram-labels.asm: the names of the variables and of the resident code."""
    lab = labels('ram.lab')
    defs = (ROOT / 'src/defs.asm').read_text() + (FULL / 'gen/vectors.asm').read_text() + (GEN / 'banks.asm').read_text()
    names = [m.upper() for m in re.findall(r'^(\w+)\s+(?:=|\.ds)', defs, re.M)]
    names += 'SETB CALLB PRG_BANK SET_MIRRORING NMI IRQ'.split()
    (GEN / 'ram-labels.asm').write_text(''.join(f'{n} = ${lab[n]:04x}\n' for n in dict.fromkeys(names) if n in lab))
    return lab


def segments(data):
    p, mem, used = 2, bytearray(65536), set()
    while p < len(data):
        a, b = struct.unpack_from('<HH', data, p)
        if a == 0xFFFF:
            p += 2
            continue
        p += 4
        mem[a:b + 1] = data[p:p + b + 1 - a]
        used |= set(range(a, b + 1))
        p += b + 1 - a
    return mem, used


def main():
    GEN.mkdir(exist_ok=True)
    banks = {}
    if not (FULL / 'gen/bank7-atari.bin').exists():
        sys.exit('run ../atari-full/build.sh first')
    fixed = dict(META_BUILD=0xBE00, SPR_START=0xB900, SYS_RENDER=0xA000, SYS_VBLANK=0xA003, SFX_COMMAND=0xA000,
                 SFX_VBLANK=0xA003, MUS_VBLANK=0xA000)
    (GEN / 'banks.asm').write_text(''.join(f'{k} = ${v:04x}\n' for k, v in {**B, **fixed}.items()))
    where, metas = meta.build(B['BANK_META'], 0x1E00)
    (GEN / 'meta-banks.asm').write_text('        dta ' + ','.join(map(str, where)) + '\n')
    patches = far_sites()

    # the resident program over NES bank 7 and the moved block
    mem, used = segments(mads('ram.asm', 'ram.xex', '-t:../gen/ram.lab', '-l:../gen/ram.lst'))
    lab = export()
    b7 = bytearray((FULL / 'gen/bank7-atari.bin').read_bytes())

    def patch(at, old, new):
        o = at - 0xC000
        assert bytes(b7[o:o + len(old)]) == old, f'${at:04x}: {bytes(b7[o:o + len(old)]).hex()}'
        b7[o:o + len(old)] = new + b'\xea' * (len(old) - len(new))
    to = lambda name, op=0x4C: bytes([op]) + struct.pack('<H', lab[name.upper()])
    for at, (old, name) in patches.items():
        patch(at, old, to(name, 0x20))
    patch(0xF8B3, bytes.fromhex('ae4900'), to('metasprite'))
    patch(0xE8ED, bytes.fromhex('ae0305'), to('hide_rest'))
    patch(0xE903, bytes.fromhex('a2fca9f0'), to('hide_all'))
    patch(0xFE1F, bytes.fromhex('a600a2fe'), to('delay'))
    patch(0xEC93, bytes.fromhex('c9eed001'), to('sound_command'))
    patch(0xECB3, bytes.fromhex('200380'), bytes.fromhex('4c04fc'))
    for at in (0xC7A7, 0xCAA0, 0xCAAA, 0xCAAF, 0xCAEE):
        patch(at, bytes.fromhex('e4e3f0fe'), to('ring_wait', 0x20))
    for a in used:
        if a >= 0xC000:
            b7[a - 0xC000] = mem[a]
    mem[0xC000:0x10000] = b7
    reloc = (FULL / 'gen/reloc.bin').read_bytes()
    assert not used & set(range(0x3000, 0x3000 + len(reloc)))
    mem[0x3000:0x3000 + len(reloc)] = reloc
    for i, (a, n) in enumerate(((0x1000, 0x2000), (0x3000, 0x1000), (0xC000, 0x1000), (0xD800, 0x2000), (0xF800, 0x800))):
        banks[B['BANK_RAM'] + i] = bytes(mem[a:a + n])

    for b in range(7):
        data = (FULL / 'gen' / ('bank6-atari.bin' if b == 6 else f'bank{b}.bin')).read_bytes()
        banks[B['PRG_LOW'] + 2 * b], banks[B['PRG_HIGH'] + 2 * b] = data[:BANK], data[BANK:]

    (GEN / 'colours.asm').write_text(rows('nes_colour', gfx.nearest() + gfx.nearest(gfx.NTSC)) + rows('slot_lo', [slot(r) & 255 for r in range(60)])
                                     + rows('slot_hi', [slot(r) >> 8 for r in range(60)]))
    banks[B['BANK_SYS']] = mads('sys.asm', 'sys.bin', '-t:../gen/sys.lab', '-l:../gen/sys.lst')
    banks[B['BANK_START']] = mads('start.asm', 'start.bin')
    effects()
    banks[B['BANK_SFX']] = mads('sfx.asm', 'sfx.bin', '-l:../gen/sfx.lst')
    music()
    for k in (0, 1):
        (GEN / 'music-bank.asm').write_text((GEN / f'music-bank{k}.asm').read_text())
        banks[B['BANK_MUS'] + k] = mads('mus.asm', f'mus{k}.bin', '-t:../gen/mus.lab', '-l:../gen/mus.lst')
    for i, data in enumerate(metas):
        (GEN / 'meta-data.bin').write_bytes(data.ljust(0x1E00, b'\0'))
        banks[B['BANK_META'] + i] = mads('meta.asm', 'meta.bin', '-l:../gen/meta.lst')
    for i in range(8):
        sets = [gfx.bg_set(16 + 2 * i + k) for k in (0, 1)]
        (GEN / 'bg-data.bin').write_bytes(b''.join(s[j] for j in range(4) for s in sets))
        banks[B['BANK_BG'] + i] = mads('bg.asm', 'bg.bin', '-l:../gen/bg.lst')
    code = []
    for shift in range(4):
        (GEN / 'shift.asm').write_text(f'SHIFT = {shift}\n')
        (GEN / 'sprite-source.bin').write_bytes(bytes(0x1000))
        (GEN / 'sprite-tables.bin').write_bytes(gfx.sprite_tables(shift))
        code.append(mads('spr.asm', 'spr.bin', '-l:../gen/spr.lst')[0x1000:])
    for s in range(16):
        source = gfx.sprite_source(s)
        for shift in range(4):
            banks[B['BANK_SPR'] + 4 * s + shift] = source + code[shift]
    banks[0] = banks[127] = mads('boot.asm', 'boot.bin')

    rom = bytearray(b'\xff' * (128 * BANK))
    for n, data in banks.items():
        assert len(data) <= BANK, (n, len(data))
        rom[n * BANK:n * BANK + len(data)] = data
    for n in (0, 1, 127):
        assert len(banks[n]) <= BANK - 32, n
        rom[(n + 1) * BANK - 32:(n + 1) * BANK] = TAIL
    OUT.write_bytes(struct.pack('>4sIII', b'CART', 42, sum(rom) & 0xffffffff, 0) + rom)
    print(f'{OUT.name}: {len(banks)} of 128 banks')


def GROUPS_BANK():
    return [int(v) for v in (GEN / 'meta-banks.asm').read_text().split()[1].split(',')]


def slot(row):
    """Where a tile row (0-59) lies in screen 0."""
    s = row % 25
    return 0x2140 if s == 24 else 0x4000 + s // 12 * 0x1000 + s % 12 * 320


if __name__ == '__main__':
    main()
