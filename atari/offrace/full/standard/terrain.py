"""64 sections per course. One solid or surface at most per section."""
from pathlib import Path
from hazards import rock,hazard
from PIL import Image,ImageDraw
out=Path('build')
# . clear, R boulder, B barricade, W water, J jump, M mud, I ice, P pit
tracks=[
 ['..W.J.R..P.J..B.', '.R..J.P..W.R..J.', '..P.J..B.R..J.W.', '.J..R.W..J.P..R.'],
 ['..R.P..J.B..P.R.', '.P..R.J..P.R..B.', '..J.P.R..W.P..J.', '.B..P.J..R.P..R.'],
 ['..W.M..J.W..M.R.', '.M..W.J..P.M..W.', '..J.W.M..B.W..M.', '.W..M.R..M.J..W.'],
 ['..I.W..J.I..R.M.', '.W..I.R..M.I..W.', '..J.I.M..W.B..I.', '.I..W.J..I.M..R.']]
import random
layout=bytearray()
for n,legs in enumerate(tracks):
    rng=random.Random(130+n)
    assert all(len(s)==16 for s in legs)
    for symbol in ''.join(legs):
        layout.append(16*rng.randrange(5)+'.RBWJMIP'.index(symbol))
(out/'routes').write_bytes(layout)
def patch(k):

    im=Image.new('L',(16,9),4)
    d=ImageDraw.Draw(im)
    if k==4: # striped log with cut end
        d.rounded_rectangle((0,2,15,8),2,fill=1,outline=0)
        d.line((2,3,12,3),3); d.line((5,5,10,5),0)
        d.ellipse((10,2,15,8),fill=2,outline=0); d.point((12,5),0)
    elif k==5:
        d.ellipse((0,2,15,8),fill=0)
        for x,y in [(2,4),(5,5),(8,3),(10,6),(4,7)]:d.line((x,y,x+2,y),1)
        for x in [3,10]:d.point((x,1),0)
    elif k==6:
        d.polygon([(0,6),(4,2),(12,1),(15,5),(11,8),(2,8)],fill=3,outline=0)
        for x in (2,6,10):d.line((x,6,x+3,3),2)
    else:
        d.ellipse((0,2,15,8),fill=0,outline=3)
        d.arc((1,3,14,7),180,360,fill=1)
    return im
# Each 128-byte slot has a 64-byte image and matching mask.
data=bytearray()
for k in range(4,8):
    for i in range(6):
        im=patch(k).resize(hazard(rock,i).size,Image.NEAREST)
        if i<2:im=hazard(rock,i)
        for dx in (0,2):
            for mask in (False,True):
                buf=bytearray()
                for y in range(im.height):
                    row=[4]*dx+[im.getpixel((x,y)) for x in range(im.width)]
                    row+=[4]*(-len(row)%4)
                    inks=[3*(v==4) if mask else v&3 for v in row]
                    buf.extend(sum(inks[x+j]<<(6-2*j) for j in range(4)) for x in range(0,len(row),4))
                assert len(buf)<=64
                data.extend(buf.ljust(64,b'\0'))
# No custom slots for clear, barricades or shallow water.
(out/'terrain').write_bytes(data)
