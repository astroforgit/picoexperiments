"""Convert Alpine Ascent's text cart into native map, POKEY and VBXE data."""
from pathlib import Path
from itertools import groupby
import re
import sys
import struct

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else ROOT / 'build'
OUT.mkdir(exist_ok=True)
sys.path.insert(0, str(ROOT.parent / 'celeste/tools'))
from make_font import FONT

raw = (ROOT.parents[1] / 'allgames/[Platform]/Alpine Ascent.p8').read_bytes().decode('latin1')
parts = re.split(r'^__(\w+)__\s*$', raw, flags=re.M)
sections = dict(zip(parts[1::2], parts[2::2]))
gfx = bytes(int(c,16) for c in ''.join(sections['gfx'].split()))
assert len(gfx) == 16384
tiles = bytes.fromhex(sections['map']) + bytes(a | b<<4 for a,b in zip(gfx[8192::2],gfx[8193::2]))
assert len(tiles) == 8192
flags = bytes.fromhex(sections['gff'])
(OUT/'tiles.bin').write_bytes(tiles)
(OUT/'flags.bin').write_bytes(flags)
vram = bytearray(0x40000)
vram[0x20000:0x24000] = gfx
for y in range(512):
    for x in range(128):
        t = tiles[(y//8)*128+112+x//8]
        vram[0x30000+128*y+x] = gfx[((t//16)*8+y%8)*128+(t%16)*8+x%8] if t else 0
for c, rows in {**FONT, '!': '.#.,.#.,.#.,...,.#.'}.items():
    for y,row in enumerate(rows.split(',')):
        for x,px in enumerate(row):
            vram[0x25000+ord(c)*16+y*3+x] = 255 if px=='#' else 0
# Lock the 3:2 vertical expansion to world rows. Advance the playfield
# by one TV scanline at a time; the HUD always starts at scanline 168.
for layout in range(8):
    bank = layout & 1
    phase = layout >> 1
    odd_origin = phase >= 2
    raster = [row for row in range(114)
              for _ in range(1 if (row + odd_origin) % 2 else 2)]
    skip = phase & 1
    raster = raster[skip:skip+168]
    raster += [row for row in range(112,128) for _ in range(1 if row%2 else 2)]
    xdl = bytearray([0x24, 8, 23, 0x10, 255])
    for r, lines in groupby(raster):
        count = len(list(lines))
        mode = 0xa0 if r == 127 else 0x20
        xdl.extend([0x62, mode, count-1] if count>1 else [0x42, mode])
        addr = (64+r)*256 + 64
        xdl.extend([addr&255, addr>>8, bank, 0, 0])
    assert len(raster)==192 and len(xdl)<=1024
    start = 0x28000 + 1024*layout
    vram[start:start+len(xdl)] = xdl
# HUD overlays use palette index 16 for opaque black. The stamina grid
# leaves its interior transparent so a single template serves all capacities.
for yy in range(8):
    for xx in range(128):
        if yy in (0,7) or xx in (0,127) or xx%14==0 and xx<=112:
            vram[0x24000+yy*128+xx]=7
for count in range(4):
    base=0x24400+count*256
    for yy in range(7):
        for xx in range(33):
            color=16
            if 1<=xx<=7 and 1<=yy<=5:
                char='o:'[(xx-1)//4]
                if (xx-1)%4<3 and FONT[char].split(',')[yy-1][(xx-1)%4]=='#':
                    color=3
            for i in range(3):
                dx,dy=abs(xx-15-7*i),abs(yy-3)
                if max(dx,dy)<=2 and dx+dy<=3 and (i<count or max(dx,dy)==2):
                    color=3
            vram[base+yy*33+xx]=color
# Static section lists let the VBXE rebuild terrain at a crossing without
# asking the 6502 to scan 1,024 tiles and submit them individually.
lists = bytearray()
starts = []
alternate = {11:12, 12:11, 29:45, 45:29, 30:46, 46:30}

def tile_command(source, dest, src_stride, dst_stride, width, height, mask=255):
    lists.extend(struct.pack('<HBHBHBHBHBBBBBBB',
        source & 65535, source >> 16, src_stride, 1,
        dest & 65535, dest >> 16, dst_stride, 1,
        width-1, height-1, mask, 0, 0, 0, 0, 8))

for section in range(7):
    starts.append(0x60000 + len(lists))
    tile_command(0, 0x40000, 0, 256, 256, 256, 0)
    animated = []
    for row in range(64):
        for col in range(16):
            tile = tiles[row*128 + section*16 + col]
            if tile:
                offset = row*1024 + col*8
                src = 0x20000 + (tile//16)*1024 + (tile%16)*8
                tile_command(src, 0x40000+offset, 128, 128, 8, 8)
                if flags[tile]&4 and tile in alternate:
                    animated.append((alternate[tile], offset))
    if section >= 3:
        tile_command(0x40000, 0x50000, 256, 256, 256, 256)
        for tile, offset in animated:
            src = 0x20000 + (tile//16)*1024 + (tile%16)*8
            tile_command(src, 0x50000+offset, 128, 128, 8, 8)
    lists[-1] = 0
assert len(lists) <= 0x20000
lists.extend(bytes(-len(lists) % 4096))
(OUT/'terrain-lists.bin').write_bytes(lists)
(OUT/'terrain-index.inc').write_text(''.join(
    name + ': .byte ' + ','.join(str((a >> shift) & 255) for a in starts) + '\n'
    for name, shift in [('terrain_lo',0), ('terrain_mid',8), ('terrain_hi',16)]))
(OUT/'vram.bin').write_bytes(vram)

snd = bytearray()
for line in sections['sfx'].split():
    assert len(line)==168
    for i in range(8,168,5):
        pitch,wave,vol,fx = int(line[i:i+2],16), *map(lambda c:int(c,16),line[i+2:i+5])
        snd.extend([pitch | (64 if wave==6 else 0), vol | fx<<4])
    snd.extend([max(1,int(line[2:4],16)),int(line[4:6],16),int(line[6:8],16),0])
(OUT/'sfx.bin').write_bytes(snd[:4*68])
# Preserve the library's 50 Hz POKEY register stream and both loop chains.
pms = (ROOT.parents[1] / 'atari-sound/rmt-variations/alpine-ascent/MUSIC.PMS').read_bytes()
assert pms[:6] == b'PMS1\x01\x0a' and pms[64:74] == bytes(range(10))
offsets = [pms[0xc0+i] + 256*pms[0x100+i] - 0x4140 for i in range(10)]
assert min(offsets) == 0 and max(offsets) < len(pms)-0x140
(OUT/'instrument-music.bin').write_bytes(pms[0x140:])
(OUT/'music-index.inc').write_text(
    'music_next: .byte ' + ','.join(map(str,pms[0x80:0x8a])) + '\n' +
    'music_lo: .byte ' + ','.join(f'<(music_data+{v})' for v in offsets) + '\n' +
    'music_hi: .byte ' + ','.join(f'>(music_data+{v})' for v in offsets) + '\n')
pitch=[]
for p in range(64):
    freq=65.406*2**(p/12)
    while 63921/(2*freq)-1>255: freq*=2
    pitch.append(round(63921/(2*freq)-1))
(OUT/'pitch.bin').write_bytes(bytes(pitch))

