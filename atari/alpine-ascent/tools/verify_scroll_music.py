"""Validate the cartridge's camera scanlines and the library's POKEY register trace."""
from pathlib import Path
from itertools import groupby
import sys

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root.parent / 'celeste/tools'))
from emu import Atari

labels = {n: int(a, 16) for _, a, n in map(str.split, (root/'build/labels').read_text().splitlines())}
pms = (root.parents[1]/'atari-sound/rmt-variations/alpine-ascent/MUSIC.PMS').read_bytes()

def registers(entry):
    regs = bytearray(9)
    while True:
        pos = pms[0xc0+entry] + pms[0x100+entry]*256 - 0x4000
        while pms[pos]:
            duration, low, high = pms[pos:pos+3]
            pos += 3
            for i in range(9):
                if (low + 256*high) & (1 << i):
                    regs[i] = pms[pos]
                    pos += 1
            for _ in range(duration):
                yield bytes(regs)
        entry = pms[0x80+entry]

def verify_music(a, hz):
    ram = a.mem.ram
    def press_m():
        head = ram[labels['.kb_head']]
        ram[labels['.kb_ring'] + head] = 0x25
        ram[labels['.kb_head']] = (head+1) & 7
        a.call(labels['.read_input'])

    def volumes():
        return [int(a.pokey[i]) & 15 for i in (1,3,5,7)]

    for _ in range(60):
        a.call(labels['.sound_tick'])
        assert not any(volumes())
    press_m()
    for entry, frames in [(0, 2452), (5, 1987)]:
        ram[labels['._music']] = entry
        score = registers(entry)
        phase = hz - 50
        for frame in range((frames*hz+49)//50):
            if frame == 100:
                ram[labels['._sfx']] = 3
            a.call(labels['.sound_tick'])
            phase += 50
            if phase >= hz:
                expected = next(score)
                phase -= hz
            assert bytes(a.pokey[:6]) == expected[:6]
            assert a.pokey[8] == expected[8]
            active = ram[labels['.ch_on']+3] and ram[labels['.ch_vol']+3]
            if not active:
                assert bytes(a.pokey[6:8]) == expected[6:8]
        assert not active
    press_m()
    for effect in (0,1,3):
        ram[labels['._sfx']] = effect
        sounded = False
        for _ in range(100):
            a.call(labels['.sound_tick'])
            levels = volumes()
            assert not any(levels[:3])
            sounded |= bool(levels[3])
        assert sounded and not any(volumes())
    ram[labels['._music']] = 5
    for _ in range(60):
        a.call(labels['.sound_tick'])
        assert not any(volumes())
    press_m()
    for _ in range(120):
        a.call(labels['.sound_tick'])
        if any(volumes()): break
    else: raise AssertionError('M did not unmute the new theme')
    print(f'{hz} Hz: both music loops match the library, including voice four after SFX.')

def verify_scroll(a):
    ram = a.mem.ram
    def poke(name, value, width=1):
        i = labels['._'+name]
        ram[i:i+width] = value.to_bytes(width, 'little')
    def peek(name, width=1):
        i = labels['._'+name]
        return int.from_bytes(ram[i:i+width], 'little')
    poke('cam', 320, 2)
    positions = []
    for tick in range(220):
        y = (320+80)*256 - tick*77
        poke('y', y//256, 2)
        poke('yf', y%256)
        a.call(labels['._follow_camera'])
        cam = peek('cam', 2)
        layout = peek('scroll_phase')
        addr = 0x28000 + layout*1024 + 5
        raster = []
        while len(raster) < 192:
            repeated = a.vram[addr] & 32
            addr += 2
            count = int(a.vram[addr])+1 if repeated else 1
            addr += int(bool(repeated))
            row = int(a.vram[addr+1])-64
            raster.extend([row]*count)
            addr += 5
        assert raster[168:] == [r for r in range(112,128) for _ in range(1 if r%2 else 2)]
        # Convert the first visible world row to its physical scanline.
        top = cam+raster[0]
        copies = len(list(next(groupby(raster))[1]))
        first = (top*3+1)//2 + (2 if top%2==0 else 1) - copies
        positions.append(first)
        assert raster[:164] == [((first+n)*2)//3-cam for n in range(164)]
    delta = [a-b for a,b in zip(positions, positions[1:])]
    assert set(delta)=={0,1}
    print('Slow ascent: all terrain advances are one TV scanline; HUD rows stay fixed.')

if __name__ == '__main__':
    for hz in (50,60):
        a = Atari(root/'alpine-ascent.xex', pal=hz==50)
        a.boot()
        a.run_frames(8)
        verify_music(a, hz)
        if hz==50:
            verify_scroll(a)
