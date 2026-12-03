from pathlib import Path
import json
from PIL import Image,ImageDraw,ImageOps
out=Path('gen'); ref=Path('insp/neatonexus')
levels=json.loads(Path('nexus/levels.json').read_text())
from terrain import rasterize
from cave import cave_tiles
out.mkdir(exist_ok=True)
ram=bytearray(0x80000)
enemy_palette=bytes.fromhex('211913 39291f 65402a 96633c c48954 f1c064 b94e2e 893d28 626337 969248 45422c 543642 915e72 c995a0 e5cda4 fff0cd')
pal=bytearray(768)
pal[:48]=Path('sprites/rumcajs.pal').read_bytes()
pal[96:144]=enemy_palette
colors=bytes.fromhex('000000 1d2b53 7e2553 008751 ab5236 5f574f c2c3c7 fff1e8 ff004d ffa300 ffec27 00e436 83769c ff77a8 ffccaa')
# Use 16 palette entries for the original tiles; requantize the scenery.
colors=colors[:36]+bytes.fromhex('29adff')+colors[36:]
# Preserve the standalone game's half-panorama framing across the taller display.
forest=Image.open('forest.png').convert('RGB').resize((256,120),Image.LANCZOS)
panorama=Image.new('RGB',(640,120))
panorama.paste(forest,(0,0))
panorama.paste(ImageOps.mirror(forest),(256,0))
panorama.paste(forest.crop((0,0,128,120)),(512,0))
cave,cave_palette=cave_tiles()
far=panorama.quantize(176)
pal[48*3:64*3]=colors;pal[64*3:240*3]=bytes(far.getpalette())[:176*3]
pal[240*3:]=cave_palette
ram[0x18000:0x18000+far.width*far.height]=bytes(n+64 for n in far.getdata())
flags=(ref/'flags.bin').read_bytes();(out/'solid.bin').write_bytes(bytes(f&1 for f in flags));gfx=Image.open(ref/'sprites.png')
for i in range(256):
    x,y=i%16*8,i//16*8
    tile=gfx.crop((x,y,x+8,y+8))
    # Tile 0 in the stage map is air, but sprite zero is part of the cart's player.
    data=bytes(0 if i==0 or n==12 else 48+n for n in tile.getdata())
    if i in cave:
        data=bytes(240+c if n!=12 else 0 for c,n in zip(cave[i].getdata(),tile.getdata()))
    ram[0x70000+i*64:0x70040+i*64]=data
    data=bytes(0 if n==0 else 48+n for n in tile.getdata())
    ram[0x74000+i*64:0x74040+i*64]=data
# Large repeated surfaces let the blitter draw an entire door or secret in one pass.
for base,id in [(0x10000,145),(0x14000,184),(0x68000,120)]:
    pattern=ram[0x70000+id*64:0x70040+id*64]
    ram[base:base+16320]=bytes(pattern[(y%8)*8+x%8] for y in range(120) for x in range(136))
# Store each opaque bounding rectangle once; the VBXE can read it backwards.
frame_info=[(0,0,0,0,0,0,0)]*96
sprite_ranges=iter([(0x4000,0x8000),(0x62000,0x68000),(0x6c000,0x70000)])
sprite_ptr,sprite_end=next(sprite_ranges)
def put_frame(i,im):
    global sprite_ptr,sprite_end
    if i & 16:
        a,bank,x,y,w,h,_=frame_info[i-16]
        frame_info[i]=(a+w-1,bank,40-x-w,y,w,h,1)
        return
    x,y,r,b=im.getbbox()
    data=im.crop((x,y,r,b)).tobytes()
    if sprite_ptr+len(data)>sprite_end:
        sprite_ptr,sprite_end=next(sprite_ranges)
    frame_info[i]=(sprite_ptr&65535,sprite_ptr>>16,x,y,r-x,b-y,0)
    ram[sprite_ptr:sprite_ptr+len(data)]=data
    sprite_ptr+=len(data)

raw=Path('sprites/rumcajs.bin').read_bytes()
for i in range(16):
    im=Image.frombytes('L',(56,64),raw[i*3584:(i+1)*3584]).resize((40,44),Image.NEAREST)
    put_frame(i,im)
    put_frame(i+16,ImageOps.mirror(im))
atlas=Image.open('sprites/woodland-creatures.png').convert('RGBA')
w,h=atlas.size
enemy_colors=[tuple(enemy_palette[n:n+3]) for n in range(0,48,3)]
def atlas_frame(atlas, columns, col, row, height, colors=enemy_colors, base=32):
    w,h=atlas.size
    tile=atlas.crop((col*w//columns,row*h//4,(col+1)*w//columns,(row+1)*h//4))
    bounds=tile.getchannel('A').point(lambda a: 255 if a>128 else 0).getbbox()
    tile=tile.crop(bounds)
    tile=tile.resize((round(height*tile.width/tile.height),height),Image.LANCZOS)
    indexed=Image.new('L',tile.size)
    indexed.putdata([0 if a<105 else base+min(range(16),key=lambda j:
        sum((x-y)**2 for x,y in zip((r,g,b),colors[j]))) for r,g,b,a in tile.getdata()])
    im=Image.new('L',(40,44))
    im.paste(indexed,((40-tile.width)//2,42-height))
    return im

for row,height in enumerate([20,22,28,26]):
    for col in range(4):
        index=32+row*4+col
        im=atlas_frame(atlas,4,col,row,height)
        put_frame(index,im)
        put_frame(index+16,ImageOps.mirror(im))
human_palette=bytes.fromhex('18181c 353849 633c30 b4794a f7b996 e9ac45 17588b 2678a7 133954 e6e8ed fcf5dd 9298a0 ae3024 d74a27 6e562d f5cf63')
pal[48:96]=human_palette
(out/'nexus.pal').write_bytes(pal)
human_colors=[tuple(human_palette[n:n+3]) for n in range(0,48,3)]
humans=Image.open('sprites/opponents.png').convert('RGBA')
for row,height in enumerate([32,41,38,39]):
    for col in range(4):
        index=64+row*4+col
        im=atlas_frame(humans,4,col,row,height,human_colors,16)
        put_frame(index,im)
        put_frame(index+16,im)
(out/'frames.h').write_text('static const Frame frames[]={'+','.join('{'+','.join(map(str,f))+'}' for f in frame_info)+'};\n')
for i,address in enumerate([0x44000,0x53000]):
    cmd=bytes([0x62,0x88,239])+address.to_bytes(3,'little')+bytes([0,1,16,255])
    start=0x7d000+i*0x800
    ram[start:start+10]=cmd
chunks={};chunkids=[]
objects=[]; bounds=[]; counts=[]
for level,blocks in enumerate(levels):
    m=rasterize(blocks)
    rec=[]; keys=locks=switches=platforms=0
    bounds.append([blocks[0][1]-1,blocks[0][2]-1,blocks[0][3],blocks[0][4]])
    for b in blocks[1:]:
        k,x,y=b[:3];x-=1;y-=1
        w,h=b[3:] if len(b)==5 else (1,1)
        if k>=64:
            link=0
            if k in (68,69):link=platforms;platforms+=1
            if k in (70,71,72):link=switches;switches+=1
            if k==73:link=keys;keys+=1
            lock=locks if k==72 else 0
            locks+=k==72
            rec.append((k,x&255,y&255,w,h,link,lock));continue
    for cy in range(0,128,32):
        for cx in range(0,256,32):
            data=b''.join(m[(cy+j)*256+cx:(cy+j)*256+cx+32] for j in range(32))
            chunkids.append(chunks.setdefault(data,len(chunks)))
    if len(chunks)>80: raise ValueError("Terrain exceeds the VBXE tile-map storage (80 unique chunks). Simplify a distant terrain block.")
    objects+=rec;counts.append(len(rec))
for data,i in chunks.items():
    ram[0x30000+i*1024:0x30400+i*1024]=data
(out/'chunks.bin').write_bytes(bytes(chunkids))
def array(v):return '{'+','.join(str(x) for x in v)+'}'
(out/'world.h').write_text('static const unsigned char bounds[6][4]={'+','.join(map(array,bounds))+'};\nstatic const unsigned char counts[]='+array(counts)+';\nstatic const Object objects[]={'+','.join(map(array,objects))+'};\n')
# Small pixel HUD glyphs and end message in VRAM.
im=Image.new('L',(80,12));d=ImageDraw.Draw(im);d.rectangle((0,0,79,11),fill=49);d.text((4,0),'FOREST SAVED',fill=58)
ram[0x78000:0x783c0]=im.tobytes()
for i in range(10):
    im=Image.new('L',(8,8));ImageDraw.Draw(im).text((1,-2),str(i),fill=55)
    ram[0x78400+i*64:0x78440+i*64]=im.tobytes()
# POKEY note events, retaining the cart's four pattern channels and note lengths.
sfx=(ref/'sfx.bin').read_bytes()
speed=[];end=[]
for i in range(64):
    notes=sfx[i*68:i*68+64];speed.append(max(1,sfx[i*68+65]))
    last=1
    for j in range(32):
        lo,hi=notes[j*2:j*2+2];pitch=lo&63;volume=(hi>>1)&7
        wave=(lo>>6)|((hi&1)<<2)
        freq=65.4064*2**(pitch/12)
        period=max(0,min(255,round(63921/(2*freq)-1)))
        off=0x8000+i*64+j*2
        ram[off:off+2]=bytes([period,([0xa0,0xa0,0xa0,0xc0,0xa0,0xa0,0x80,0x80][wave])+(volume if volume else 0)])
        if volume:last=j+1
    end.append(last)
(out/'audio.h').write_text('static const unsigned char speed[]='+array(speed)+';\nstatic const unsigned char noteend[]='+array(end)+';\n')
# Index stationary objects by camera region. Movers are indexed live by the 6502.
candidates=bytearray();start=0
for area,count in enumerate(counts):
    for cy in range(8):
        for cx in range(16):
            indices=[]
            for idx,(k,x,y,w,h,link,lock) in enumerate(objects[start:start+count]):
                if k in (68,69) or k>=79:continue
                if x*8 <= (cx+1)*128+112 and (x+w)*8>=cx*128-112 and y*8<=(cy+1)*128+104 and (y+h)*8>=cy*128-104:
                    indices.append(idx)
            ptr=0x9000+(area*128+cy*16+cx)*3
            ram[ptr:ptr+3]=len(candidates).to_bytes(2,'little')+bytes([len(indices)])
            candidates.extend(indices)
    start+=count
assert len(candidates)<=8192
ram[0x79000:0x79000+len(candidates)]=candidates
load=[]
for i in range(128):
    if any(ram[i*4096:i*4096+4096]) or i in range(0x30,0x44):
        (out/('n%02x.bin'%i)).write_bytes(ram[i*4096:i*4096+4096])
        load.append(' org banknum\n dta %d\n org $a000\n ins "gen/n%02x.bin"\n ini upload'%(i,i))
(out/'nexus-load.asm').write_text('\n'.join(load)+'\n')
