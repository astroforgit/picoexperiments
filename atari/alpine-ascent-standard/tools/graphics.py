"""Compile narrow-playfield ANTIC characters, GTIA players and the title bitmap."""
from pathlib import Path
import sys

build = Path('build')
sys.path.insert(0, '../celeste/tools')
from make_font import FONT
atlas = (build/'vram.bin').read_bytes()[0x20000:0x24000]
tiles = (build/'tiles.bin').read_bytes()
flags = (build/'flags.bin').read_bytes()

def pixel(tile, x, y):
    return atlas[((tile//16)*8+y)*128+(tile%16)*8+x]

def packed(row):
    return sum(v << (6-2*i) for i,v in enumerate(row))

# In ANTIC 4/5 the character high bit selects PF3 in place of PF2.
def ink(t,x,y):
    v = pixel(t,x,y)
    if t==0 or not v: return 0
    if flags[t]&128: return 2 if (x+y)%7==0 else 1
    if flags[t]&8: return {12:2,6:2,7:3}.get(v,1)
    if flags[t]&4: return 3 if v in (8,9) else 1
    return 1 if v in (4,5,2) else 2 if v in (6,13) else 3

glyphs=[bytes(8)]
left=bytearray(256)
right=bytearray(256)
used={tiles[r*128+x] for r in range(64) for x in range(112)} | {29,30,45,46}
used.update(tiles[r*128+x] for r in range(64) for x in range(112,128))
for t in sorted(used):
    for half,table in enumerate((left,right)):
        bitmap=bytes(packed([ink(t,x+4*half,y) for x in range(4)]) for y in range(8))
        if bitmap not in glyphs: glyphs.append(bitmap)
        table[t]=glyphs.index(bitmap) | (128 if flags[t]&4 else 0)
assert len(glyphs)<80
charset=bytearray(b''.join(glyphs).ljust(1024,b'\0'))
for index,ch in enumerate('abcdefghijklmnopqrstuvwxyz0123456789:-'):
    for y,row in enumerate(FONT[ch].split(',')):
        bits=sum(0xC0>>(x*2) for x,v in enumerate(row) if v=='#')
        charset[(80+index)*8+1+y]=bits
(build/'charset.bin').write_bytes(charset)
# A separate HUD charset leaves all 128 terrain character slots available.
# Each meter character covers four PICO pixels, with white top/bottom edges.
# Pixel codes: 0 spent, 1 available, 2 divider, 3 locked (or magma with bit 7).
hud_font=bytearray(1024)
hud_font[80*8:]=charset[80*8:]
patterns=set()
for cap in range(56,141,14):
    for current in range(-14,cap+1):
        for x in range(0,128,4):
            px=[2 if k in (0,127) or (k<=112 and k%14==0) else
                1 if k<=current else 3 if k>cap else 0 for k in range(x,x+4)]
            patterns.add(packed(px))
            if x<=current<x+4 and px[current-x]==1:
                # In a boundary cell, white hatching distinguishes the
                # locked remainder when the fourth color marks hot rock.
                px=[2 if v==3 else v for v in px]
                px[current-x]=3
                patterns.add(packed(px))
assert len(patterns)<79
codes=bytearray(256)
for index,bits in enumerate(sorted(patterns),1):
    codes[bits]=index
    hud_font[index*8:index*8+8]=bytes([0xaa]+[bits]*6+[0xaa])
# Reverse mapping for recoloring the single magma-warning pixel.
hot_base=bytearray(1+len(patterns))
for bits in patterns:
    hot_base[codes[bits]]=packed([2 if v==3 else v for v in [(bits>>n)&3 for n in (6,4,2,0)]])
(build/'hot-base.bin').write_bytes(hot_base)
(build/'hud-font.bin').write_bytes(hud_font)
(build/'meter-codes.bin').write_bytes(codes)
(build/'tilecodes.bin').write_bytes(left+right)

# Each climber frame has a jacket and a face/boots hardware player.
shapes=bytearray()
for flip in (False,True):
    for t in range(49,55):
        for light in (False,True):
            for y in range(8):
                row=0
                for x in range(8):
                    v=pixel(t,7-x if flip else x,y)
                    lit=v in (7,10,15,4,5)
                    if v and lit==light: row |= 128>>x
                shapes.append(row)
for t in (20,21,22,36,37,38,23,39,41,55,62):
    for y in range(8):
        shapes.append(sum(128>>x for x in range(8) if
            (pixel(t,7-x,y) in (11,10) if t in (20,21,22,36,37,38) else pixel(t,x,y)!=0)))
(build/'players.bin').write_bytes(shapes)

# Title art comes from the cart's nine-by-four tile logo.
w,h=128,96
pic=[[0]*w for _ in range(h)]
for x in range(w):
    ridge=68+abs((x+12)%48-24)//2+abs(x%13-6)//3
    near=78+abs((x+28)%66-33)//3
    for y in range(ridge,h): pic[y][x]=2 if y<ridge+2 else 1
    for y in range(near,h): pic[y][x]=1
def text(s,y,c):
    xx=(128-len(s)*4)//2
    for ch in s:
        for ry,row in enumerate(FONT[ch].split(',')):
            for rx,p in enumerate(row):
                if p=='#':pic[y+ry][xx+rx]=c
        xx+=4
for y in range(32):
    for x in range(72):
        v=pixel(64+(y//8)*16+x//8,x%8,y%8)
        if v:pic[15+y][28+x]=3 if v in (7,10,15) else 1
text('tyler r davis',50,3)
text('press fire to start',63,3)
text('atari version by astrofor',87,3)
(build/'title.bin').write_bytes(bytes(packed(row[x:x+4]) for row in pic for x in range(0,128,4)))
