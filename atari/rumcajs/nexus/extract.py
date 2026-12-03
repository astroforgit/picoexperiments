"""Decode the cartridge with the existing pico archive decoder."""
from pathlib import Path
import sys
import re
import json
from PIL import Image
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root.parents[1]/'scrip'))
from pico_convert import cart_bytes,build_p8
out=root/'insp/neatonexus'
out.mkdir(exist_ok=True)
cart=cart_bytes(root/'insp/neatonexus-3.p8.png')
_,p8,lua=build_p8(cart)
palette=bytes.fromhex('000000 1d2b53 7e2553 008751 ab5236 5f574f c2c3c7 fff1e8 ff004d ffa300 ffec27 00e436 29adff 83769c ff77a8 ffccaa')
glyphs={148:'⬆️',151:'❎',131:'⬇️'}
def text_cart(data):
    return ''.join(glyphs[x] if x in glyphs else chr(x) for x in data).encode('utf-8')
# P8 text uses the Unicode equivalents of the cart's three button glyphs.
label=Image.open(root/'insp/neatonexus-3.p8.png').convert('RGB').crop((16,24,144,152))
label.save(out/'label.png')
rgb=[tuple(palette[n:n+3]) for n in range(0,48,3)]
def nearest(color):
    return min(range(16),key=lambda i:sum((v-w)**2 for v,w in zip(color,rgb[i])))
lookup={c:nearest(c) for _,c in label.getcolors(16384)}
pixels=bytes(lookup[c] for c in label.getdata())
rows=[bytes(''.join(format(n,'x') for n in pixels[y:y+128]),'ascii') for y in range(0,16384,128)]
p8=p8.replace(b'__gff__',b'__label__\n'+b'\n'.join(rows)+b'\n__gff__',1)
musicrows=[]
for i in range(64):
    chan=cart[0x3100+4*i:0x3104+4*i]
    mode=sum((chan[n]>>7)<<n for n in range(3))
    musicrows.append(('%02x '%mode+bytes(v&127 for v in chan).hex()).encode())
p8=text_cart(p8.split(b'__music__\n')[0]+b'__music__\n'+b'\n'.join(musicrows)+b'\n')
for name,data in [('game.lua',text_cart(lua)),('neatonexus.p8',p8),('gfx.bin',cart[:8192]),('map.bin',cart[8192:12288]+cart[4096:8192]),('flags.bin',cart[12288:12544]),('music.bin',cart[12544:12800]),('sfx.bin',cart[12800:17152])]:
    (out/name).write_bytes(data)
gfx=Image.frombytes('P',(128,128),bytes(n for b in cart[:8192] for n in (b&15,b>>4)))
gfx.putpalette(palette);gfx.save(out/'sprites.png')
data=[bytes.fromhex(re.search(rb'add\(leveldata,"([a-f0-9]+)"',lua)[1].decode())]
i=8192
for size in map(int,re.search(rb'levelmap,binlens,leveldata=.*?split"([0-9,]+)",\{\}',lua)[1].split(b',')):
    data.append(cart[i:i+size]);i+=size
levels=[]
for raw in data:
    blocks=[];i=0
    while i<len(raw):
        count=3 if raw[i]>69 else 5
        rec=list(raw[i:i+count]);assert len(rec)==count
        blocks.append([rec[0]]+[v if v!=255 else -1 for v in rec[1:]])
        i+=count
    levels.append(blocks)
(out/'levels.json').write_text(json.dumps(levels,separators=(',',':')))
print([(len(l),l[0],sum(b[0]>=64 for b in l)) for l in levels])
