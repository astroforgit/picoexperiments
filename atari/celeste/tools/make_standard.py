"""Pack stock ANTIC sprites, font and individually addressable room streams."""
from pathlib import Path
from make_font import FONT

root = Path(__file__).resolve().parents[1]
out = root / 'gen' / 'standard'
out.mkdir(parents=True, exist_ok=True)
colors = [0,1,1,1,2,1,3,3,2,2,3,2,1,1,2,3]
gfx = (root/'data/gfx.bin').read_bytes()
flags=(root/'pico/cart.bin').read_bytes()[0x3000:0x3100]
tiles = bytearray()
for t in range(128+48):
    tile = t if t < 128 else (t-128)%16
    for y in range(8):
        for half in range(2):
            byte=0
            for i in range(4):
                x=(tile%16)*8+half*4+i
                c=(gfx[((tile//16)*8+y)*64+x//2]>>(4*(x%2)))&15
                if t>=128 and c==8:
                    c=(7,11,12)[(t-128)//16]
                # A stipple distinguishes distant rock from solid platforms.
                pixel=0 if flags[tile]&4 and (x+y)%2 else colors[c]
                byte=byte*4+pixel
            tiles.append(byte)
(out/'tiles.bin').write_bytes(tiles)
(out/'font.bin').write_bytes(bytes(sum((v=='#')<<(2-i) for i,v in enumerate(row)) for pattern in FONT.values() for row in pattern.split(',')))
world=(root/'data/map.bin').read_bytes()
stream=bytearray()
offsets=[]
for room in range(32):
    offsets.append(len(stream))
    a=16*(room%8)+2048*(room//8)
    data=b''.join(world[a+128*y:a+128*y+16] for y in range(16))
    # Each room is independent. A match can extend into bytes being copied.
    cost=[0]*257
    choice=[None]*256
    for i in range(255,-1,-1):
        size,n=min((1+n+cost[i+n],n) for n in range(1,min(128,256-i)+1))
        choice[i]=(n,0)
        for previous in range(i):
            length=0
            while length<min(130,256-i) and data[i+length]==data[previous+length]:
                length+=1
            if length>=3 and 2+cost[i+length]<size:
                choice[i]=(length,i-previous)
                size=2+cost[i+length]
        cost[i]=size
    i=0
    while i<256:
        length,distance=choice[i]
        if distance:stream.extend((128+length-3,distance))
        else:
            stream.append(length-1)
            stream.extend(data[i:i+length])
        i+=length
(out/'rooms.bin').write_bytes(stream)
def table(name,values):
    return name+'\n'+''.join('        dta '+','.join(map(str,values[i:i+16]))+'\n' for i in range(0,len(values),16))
asm=table('stock_colors',colors)+table('room_offset_lo',[i&255 for i in offsets])+table('room_offset_hi',[i>>8 for i in offsets])
asm+=table('rev_pairs',[sum((i>>(j*2)&3)<<(6-j*2) for j in range(4)) for i in range(256)])
asm+=table('keep_pairs',[sum(3<<(j*2) for j in range(4) if not (i>>(j*2)&3)) for i in range(256)])
masks=[[],[]]
for radius in (1,2):
    for shift in range(4):
        for row in range(8):
            inset=int(row in (0,2*radius))
            mask=0
            if row<=2*radius:
                for x in range(inset,2*radius+1-inset):
                    mask|=3<<(14-2*(shift+x))
            masks[0].append(mask>>8)
            masks[1].append(mask&255)
asm+=table('circle_left',masks[0])+table('circle_right',masks[1])
# The moving ledge is two tiles wide. Pack its four visible rows once for
# each sub-byte alignment. On this palette its ice pixels all share one ink.
platform=[]
for shift in range(4):
    for y in range(4):
        row=[0]*20
        for x in range(16):
            sx=11*8+x
            c=(gfx[y*64+sx//2]>>(4*(sx%2)))&15
            assert colors[c] in (0,3)
            row[shift+x]=colors[c]
        platform.extend(sum(row[j+k]<<(6-2*k) for k in range(4)) for j in range(0,20,4))
asm+=table('platform_rows',platform)
font_masks=[sum(3<<(14-2*(shift+x)) for x in range(3) if row & (4>>x))
            for shift in range(4) for row in range(8)]
asm+=table('font_left',[m>>8 for m in font_masks])+table('font_right',[m&255 for m in font_masks])
(out/'tables.asm').write_text(asm)
