"""Repack the supplied interlaced CGA screen for two ANTIC modes."""
import sys
from pathlib import Path
sys.path.insert(0,'..')
from art import picture
from PIL import Image
src=picture('TITLE')
out=bytearray()
preview=Image.new('P',(320,200))
preview.putpalette(bytes.fromhex('385592 ec872c f5f5ee 06060b'))
for y in range(200):
    line=[]
    if y<87:
        # Keep outlines when collapsing pixel pairs. Avoid orange fringes
        # on black letters against the blue sky.
        pairs=((3,3,1,1),(3,0,1,2),(1,1,1,2),(1,2,2,2))
        for x in range(0,320,2):
            a,b=src.getpixel((x,y)),src.getpixel((x+1,y))
            ink=pairs[a][b]
            if y>=31 and {a,b}=={0,2} and ((x//2+y)&1): ink=3
            if y<16 and max(a,b)==3: ink=2
            line.extend([ink]*2)
        out.extend(sum(line[x+2*i]<<(6-2*i) for i in range(4)) for x in range(0,320,8))
    else:
        # Single-pixel type and the original stippled shadows.
        for x in range(320):
            v=src.getpixel((x,y))
            line.append(2 if v else 3)
        out.extend(sum((line[x+i]==2)<<(7-i) for i in range(8)) for x in range(0,320,8))
    preview.paste(Image.frombytes('P',(320,1),bytes(line)),(0,y))
assert len(out)==8000
Path('build/opening').write_bytes(out)
preview.convert('RGB').resize((640,400),Image.NEAREST).save('build/opening.png')
