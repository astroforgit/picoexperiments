"""Generate XE-only terrain profiles and masked animation banks."""
from pathlib import Path
from math import sin, tau
from PIL import Image,ImageDraw
from trucks import rear_view
out=Path('build')
# Perspective stays fixed at the contact patch. Remap the intermediate
# depths for convex crests and concave valleys, then invert for road DMA.
profiles=bytearray()
for grade in range(-6,7):
    ys=[y+grade*sin(y*tau/82)**1.25 for y in range(42)]
    assert all(a<b for a,b in zip(ys,ys[1:]))
    profiles.extend(min(range(42),key=lambda j:abs(ys[j]-y)) for y in range(42))
    profiles.extend(round(ys[y]) for y in (out/'bottoms').read_bytes())
(out/'grades').write_bytes(profiles)
(out/'terrainwave').write_bytes(bytes(round(6+4*sin(tau*i/64)+2*sin(tau*i/32)) for i in range(256)))
# Rear three-quarter views. The chassis and wheel mounts stay anchored.
def truck(model,turn,stroke):
    im=rear_view(model)
    if turn<0:return truck(model,-turn,stroke).transpose(Image.FLIP_LEFT_RIGHT)
    d=ImageDraw.Draw(im)
    if turn:
        # The cab turns into the corner, exposing the far side of the bed.
        for y in range(8):
            dx=turn if y<5 else 1
            im.paste(4,(0,y,22,y+1))
            im.paste(rear_view(model).crop((0,y,22-dx,y+1)),(dx,y))
        d.line((2,7,4+turn,2),0)
        d.line((3,7,5+turn,3),2)
        d.line((19,5,21,6),0)
        d.line((19,7,19,10),2)
        if turn==2:
            d.line((2,8,2,11),2)
            d.line((4,7,4,10),0)
    # Tail lamps, axle, differential and alternating treads.
    d.rectangle((2,12,19,15),fill=4)
    d.line((5,12,16,12),0)
    d.rectangle((9,12,12,13),fill=0)
    for x in [2,14]:
        squat=stroke and ((x==2 and turn) or not turn)
        d.rectangle((x,12,x+5,15-int(bool(squat))),fill=0)
        d.line((x+1,12,x+4,12),1)
        for t in (0,2,4):d.point((x+t+stroke,13),1)
        if not squat:d.point((x+3-stroke,14),1)
    return im

def planes(im,dx):
    pens,mask=bytearray(),bytearray()
    for y in range(16):
        row=[4]*dx+[im.getpixel((x,y)) for x in range(22)]
        row+=[4]*(-len(row)%4)
        for x in range(0,len(row),4):
            pens.append(sum((row[x+j]&3)<<(6-2*j) for j in range(4)))
            mask.append(sum((row[x+j]==4)*3<<(6-2*j) for j in range(4)))
    return pens+mask
for bank in range(2):
    data=bytearray()
    pointers=[]
    for model in range(2):
        for turn in range(-2,3):
            for stroke in range(2):
                im=truck(2*bank+model,turn,stroke)
                for dx in range(4):
                    pointers.append(0x4000+len(data))
                    data.extend(planes(im,dx))
    assert len(data)==16000
    (out/f'poses{bank}').write_bytes(data)
(out/'poseslo').write_bytes(bytes(p&255 for p in pointers))
(out/'poseshi').write_bytes(bytes(p>>8 for p in pointers))

# Starter gantry and waved cloth use the resident bytes vacated by the
# original fixed player sprite. Lettering is drawn at ANTIC D resolution.
from PIL import ImageFont
def pack(im):
    a=list(im.getdata())
    return bytes(64*p+16*q+4*r+s for p,q,r,s in zip(a[::4],a[1::4],a[2::4],a[3::4]))
flags=bytearray()
for name in ['START','FINISH']:
    im=Image.new('L',(56,9))
    d=ImageDraw.Draw(im)
    d.line((0,0,55,0),2)
    d.line((0,8,55,8),2)
    font=ImageFont.truetype('DejaVuSansMono-Bold.ttf',9)
    l,t,r,b=d.textbbox((0,0),name,font=font)
    d.fontmode='1'
    d.text(((56-r+l)//2,(9-b+t)//2-t),name,fill=3,font=font)
    for x in range(6):
        for y in range(1,8):
            if (x//2+y//2)&1:
                im.putpixel((x,y),3)
                im.putpixel((55-x,y),3)
    flags+=pack(im)
for phase in range(4):
    im=Image.new('L',(16,8),2)
    for x in range(16):
        dy=round(sin(x*.35+phase*tau/4))
        for y in range(6):
            im.putpixel((x,1+y+dy),3 if (x//3+y//2)&1 else 0)
    flags+=pack(im)
assert len(flags)==380
(out/'flags').write_bytes(flags)
