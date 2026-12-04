"""Build the standalone Atari XL/XE comic. Run from this directory."""
from pathlib import Path
import struct
import textwrap
import subprocess
import shutil
import os
from PIL import Image

root = Path(__file__).resolve().parent
os.chdir(root)
build = root/'build'
build.mkdir(exist_ok=True)
pages = Path('poem.txt').read_text(encoding='utf-8').strip().split('\n\n')
palette = Image.new('P',(1,1))
inks = [(15,16,14),(235,100,15),(255,216,157),(21, 78,77)]
palette.putpalette([c for rgb in inks for c in rgb]+[15,16,14]*252)
def get_panels(name, cols, rows):
    im=Image.open(name).convert('RGB')
    for y in range(rows):
        for x in range(cols):
            yield im.crop((x*im.width//cols+2,y*im.height//rows+2,
                           (x+1)*im.width//cols-2,(y+1)*im.height//rows-2))
panels=list(get_panels('comic-plate.png',2,4))[:7]+list(get_panels('ending.png',1,2))
# Custom screen codes occupy unused positions in the XL character set.
glyphs={
 'ł':[0x30,0x10,0x1c,0x38,0x50,0x10,0x38,0],
 'ż':[0x10,0,0x7c,0x08,0x10,0x20,0x7c,0],
 'ę':[0,0,0x38,0x44,0x7c,0x40,0x3c,0x0c],
 '–':[0,0,0,0x7e,0,0,0,0],
 'ą':[0,0,0x38,0x04,0x3c,0x44,0x3c,0x0c],
 'ś':[0x08,0x10,0x3c,0x40,0x38,0x04,0x78,0],
 'ź':[0x08,0x10,0x7c,0x08,0x10,0x20,0x7c,0],
 'ó':[0x08,0x10,0x38,0x44,0x44,0x44,0x38,0],
}
special={c:64+i for i,c in enumerate(glyphs)}
def screen(text):
    assert len(text)<=32,text
    data=[]
    for c in text.ljust(32):
        if c in special:data.append(special[c])
        elif ' '<=c<='_':data.append(ord(c)-32)
        elif 'a'<=c<='z':data.append(ord(c))
        else:raise ValueError(c)
    return bytes(data)
def word(n):return struct.pack('<H',n)
records=bytearray()
lists=bytearray()
assert len(pages)==len(panels)<=13
for i,(paragraph,im) in enumerate(zip(pages,panels)):
    pixels=im.resize((128,80),Image.Resampling.LANCZOS).quantize(palette=palette,dither=Image.Dither.NONE)
    values=[n if n<4 else 0 for n in pixels.tobytes()]
    art=bytes((a<<6)|(b<<4)|(c<<2)|d for a,b,c,d in zip(*[iter(values)]*4))
    body=sum((textwrap.wrap(line,32,break_long_words=False,break_on_hyphens=False) for line in paragraph.splitlines()),[])
    assert len(body)<=5
    lines=[f'KURCZE BLADE{i+1:>18}/{len(pages)}']+body+['']*(5-len(body))
    lines+=['LEWO: WSTECZ    FIRE: '+('OD NOWA' if i+1==len(pages) else 'DALEJ')]
    addr=0x3000+len(records)
    caption=addr+len(art)
    records+=art+b''.join(screen(line) for line in lines)
    # ANTIC mode D doubles each bitmap line. Reload LMS on a 4 KB crossing.
    dl=bytearray([0x70,0x42])+word(caption)+bytes([0x30])
    for y in range(80):
        a=addr+y*32
        dl+=bytes([0x4d])+word(a) if y==0 or a%4096==0 else bytes([0x0d])
    dl+=bytes([0x30])
    # Explicit LMS on each text row also handles crossings in the captions.
    for row in range(1,7):dl+=bytes([0x42])+word(caption+32*row)
    dl+=bytes([0x41])+word(0x2800+i*128)
    assert len(dl)<=128
    lists+=dl.ljust(128,b'\0')
(build/'glyphs.bin').write_bytes(bytes(n for glyph in glyphs.values() for n in glyph))
(build/'pages.inc').write_text(f'page_count={len(pages)}\n')
cc=Path(shutil.which('ca65') or root/'../../alpine-ascent/build/toolchain/bin/ca65')
subprocess.run([str(cc), 'player.s','-o',str(build/'player.o')],check=True)
subprocess.run([str(cc.with_name('ld65')),'-C','player.cfg','-o',str(build/'player.bin'),str(build/'player.o')],check=True)
def segment(addr,data):return word(addr)+word(addr+len(data)-1)+data
code=(build/'player.bin').read_bytes()
assert len(code)<=1024 and len(records)<=0x9000
xex=b'\xff\xff'+segment(0x2000,code)+segment(0x2800,lists)+segment(0x3000,records)+segment(0x02e0,word(0x2000))
(root.parent/'kurcze-blade-intro.xex').write_bytes(xex)
print(f'{len(pages)} pictures, {len(records)} page bytes, {len(code)} player bytes, {len(xex)} XEX bytes.')
