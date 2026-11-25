"""Compile the cartridge's screen palette, tile palette passes and HUD glyphs."""
from PIL import Image
PICO=[0x000000,0x1d2b53,0x7e2553,0x008751,0xab5236,0x5f574f,0xc2c3c7,0xfff1e8,
      0xff004d,0xffa300,0xffec27,0x00e436,0x29adff,0x83769c,0xff77a8,0xffccaa,
      0x291814,0x111d35,0x422136,0x125359,0x742f29,0x49333b,0xa28879,0xf3ef7d,
      0xbe1250,0xff6c24,0xa8e72e,0x00b543,0x065ab5,0x754665,0xff6e59,0xff9d81]
# Four adjacent VBXE palette entries share a travelling highlight.
WATER_COLORS=(0x382534,0x493341,0x604054,0x493341)
def water_rgb(phase):
    return [b for i in range(4) for b in WATER_COLORS[(phase+i)%4].to_bytes(3,'big')]
def palette(defs):
    screen=[int(defs['l9'][k]) for k in range(1,17)]
    ids=[0]+[v-112 if v>=128 else v for v in screen]+[0]*15+list(range(32))
    rgb=[v for i in ids for v in PICO[i].to_bytes(3,'big')]
    rgb[17*3:21*3]=water_rgb(0)
    return rgb
def terrain_tile(sheet,raw,defs,tile,column):
    if not tile: return Image.new('L',(8,8),16)
    x,y=(tile%16)*8,(tile//16)*8
    pixels=sheet.crop((x,y,x+8,y+8))
    lookup={int(k):int(v) for k,v in defs['la'].items()}
    phase=defs['oM'][3]
    lookup.update({int(k):int(v) for k,v in phase.items()})
    if raw[0x3000+tile]&128:
        water=defs['oB'][(column*3)%len(defs['oB'])+1]
        lookup.update({int(k):int(v) for k,v in water.items()})
    # pal(ll,2) supplies two inks for the fillp(0x659a) tile pass.
    data=[]
    for i,c in enumerate(pixels.getdata()):
        ink=lookup.get(c,c)
        if ink==7:
            bit=15-(i%4+(i//8%4)*4)
            ink=13 if 0x659a&(1<<bit) else 4
        if raw[0x3000+tile]&128 and c in (12,15) and (column+i//8)%2==0:
            ink=17+(column+i%8+i//8)%4
        data.append(ink or 16)
    pixels.putdata(data)
    return pixels
def label_image(path):
    im=Image.open(path).convert('RGB').crop((16,24,144,152))
    colors=[tuple(c.to_bytes(3,'big')) for c in PICO]
    cache={}
    out=Image.new('L',im.size)
    for c in set(im.getdata()):
        cache[c]=32+min(range(32),key=lambda i:sum((a-b)**2 for a,b in zip(c,colors[i])))
    out.putdata([cache[c] for c in im.getdata()])
    return out
GLYPHS=['75557','26227','71747','71717','55711','74717','74757','71111','75757','75717']
def glyph(rows,color):
    im=Image.new('L',(3,len(rows)))
    im.putdata([color if int(r,16)&bit else 0 for r in rows for bit in (4,2,1)])
    return im
