"""Standard XL/XE graphics. Original DOS data is read directly from the archive."""
from pathlib import Path
from zipfile import ZipFile
from PIL import Image,ImageDraw
import random,math
out=Path('build')
# Menu text is generated from a shared stock/VBXE vocabulary.
words=out/'words.asm'
words.write_text(words.read_text().replace('PUSH DOWN DURING RACE FOR SERVICE','DOWN OR SPACE FOR SERVICE').replace('REFUEL AT EACH CHECKPOINT','AUTO FUEL AT CHECKPOINTS'))
zipfile=ZipFile('../../4X4OffRoad.zip')
def pixels(name):
    d=zipfile.read('4X4OffRoad/'+name+'.PCK')
    b=b''.join(bytes([v])*n for v,n in zip(d[::2],d[1::2]))
    return bytes((v>>s)&3 for v in b for s in (6,4,2,0))
def pack(row):
    assert len(row)%4==0
    return bytes(a*64+b*16+c*4+d for a,b,c,d in zip(*[row[x::4] for x in range(4)]))
def shift(y,b):
    return round((b-16)*5*((83-y)/83)**2)
asm=open(out/'tables.asm','w')
def table(name,values):
    b=bytes(v&255 for v in values)
    (out/name).write_bytes(b)
    asm.write(name+" ins 'build/"+name+"'\n")
# A periodic loop with a maximum one-step change, including the wrap.
turns=[16+round(9*math.sin(math.tau*2*i/256)+4*math.sin(math.tau*4*i/256)-2*math.sin(math.tau*7*i/256)) for i in range(256)]
assert max(abs(x-turns[i-1]) for i,x in enumerate(turns))<=2
table('turns',turns)
table('drifts',[round((16-i)*.18) for i in range(33)])
table('bottoms',[2+round(37*(i/63)**1.6) for i in range(64)])
for j,lane in enumerate([-66,-32,0,32,66,-138,138]):
    table('lane'+str(j),[round(lane*(.12+.88*(i/63)**1.6)) for i in range(64)])
table('lane_lo',[(i//16)*64 for i in range(97)])
table('lane_hi',[(i//16)*64>>8 for i in range(97)])
print("        .ifdef xe\n        icl 'resident.asm'\n        .else",file=asm)
table('lanes',[random.Random(i+501).randrange(5)*16 for i in range(256)])
print("        .endif",file=asm)
table('progress',[int(i*100/128) for i in range(128)])
panel=pixels('ROAD')
# Retain a single-pixel line when it borders black. Keep the two CGA fields in order.
dash=[]
for y in range(139,191):
    i=(y%2)*32768+y//2*320
    for x in range(0,320,2):
        a,b=panel[i+x:i+x+2]
        dash.append(a or b)
# The workshop clock has no role in a race. Label the instrument inset.
for y in range(34,45):
    for x in range(8,27):dash[y*160+x]=0
for y,row in enumerate(['111','100','101','101','111']):
    for x,bit in enumerate(row):
        if bit=='1':dash[(36+y)*160+10+x]=3
from panel import paint_dashboard,service_tiles
panel=paint_dashboard(dash)
(out/'dash').write_bytes(pack(panel))
(out/'partsheet').write_bytes(pack(service_tiles(panel)))
(out/'meters').write_bytes(pack([v for n in range(10) for v in [3]*(n*2)+[1]*(18-n*2)+[0,0]]))
road=bytearray()
radii=[]
for y in range(42):
    half=5+round(y*1.52)
    radii.append(half+1)
    for phase in range(2):
        for sub in range(2):
            vals=[]
            for x in range(-128,128):
                sx=x+sub*2
                d=abs(sx)
                if d>=half+2:
                    c=2
                    if y>3 and (d*7+y*13)%47==0:c=1
                elif d>=half:c=3 if phase else 0
                elif abs(d-round(half*.56))<1+y//21:c=0 if phase else 1
                else:
                    c=1
                    if y>10 and (sx*7+y*19)%79==0:c=2
                vals.append(c)
            road+=pack(vals)
(out/'road').write_bytes(road)
# Inclusive edges in the unshifted 256-pixel source row.
(out/'edges').write_bytes(bytes(128-r for r in radii)+bytes(128+r for r in radii))
# Rows are page-aligned. Two offsets at 2-pixel spacing and two tread phases.
asm.write('        .if *>$4000\n        .error "overlap"\n        .endif\n        org $8200\n')
print("        .ifdef xe\n        icl 'enhanced.asm'\n        .else",file=asm)
table('curve',[12+round(-shift(y*2,b)/4)//2+64*(round(-shift(y*2,b)/4)&1) for b in range(33) for y in range(42)])
table('curvelo',[b*42 for b in range(33)])
table('curvehi',[b*42>>8 for b in range(33)])
print('        .endif',file=asm)
table('rowlo',[y*40 for y in range(42)])
table('rowhi',[y*40>>8 for y in range(42)])
# Pre-shifted masked sprites, stored in separate mask and pixel planes.
blob=bytearray()
masks=bytearray()
records=[]
def sprite(im,steps=2):
    for dx in range(0,4,4//steps):
        w=(im.width+dx+3)//4
        records.append((0x7000+len(blob),w,im.height))
        for y in range(im.height):
            r=[4]*dx+[im.getpixel((x,y)) for x in range(im.width)]
            r.extend([4]*(4*w-len(r)))
            for m,p in zip(pack([3 if v==4 else 0 for v in r]),pack([v&3 for v in r])):
                blob.append(p);masks.append(m)
from trucks import rear_view
def scale(im,w,h):return im.resize((w,h),Image.NEAREST)
sprite(rear_view(0),4)
assert len(blob)==400
for i in range(6):
    rival=scale(rear_view(4),5+i*3,3+i*2)
    # Nearest-neighbour scaling can drop the whole roof rail. Restore it
    # and two tail lamps after resizing so dark courses retain contrast.
    if i>=2:
        for x in range(rival.width//3,rival.width-rival.width//3):
            rival.putpixel((x,1),3)
        for x in (rival.width//6,rival.width-1-rival.width//6):
            rival.putpixel((x,rival.height*2//3),3)
    sprite(rival)
# bankcopy transfers two whole pages, including the first 112 rival bytes.
skins=bytearray()
for n in range(4):
    im=rear_view(n)
    skin=bytearray()
    for dx in range(4):
        for y in range(16):
            line=[0]*dx+[im.getpixel((x,y))&3 for x in range(22)]
            skin+=pack(line+[0]*((-len(line))%4))
    skins+=bytes(v&(~m&255) for v,m in zip(skin,masks))+blob[400:512]
assert skins[:512]==blob[:512] and len(skins)==2048
(out/'skins').write_bytes(skins)
def obs(course,group,i):
    b=pixels(course+'OBS')[1024*(6*group+i):]
    im=Image.frombytes('L',(24,21),bytes(4 if m else (0,3,2,3)[v] for m,v in zip(b[:504],b[520:1024])))
    box=im.point(lambda x:255 if x!=4 else 0).getbbox()
    im=im.crop(box)
    return scale(im,max(2,(im.width+1)//2),max(2,(im.height+1)//2))
from hazards import rock,barricade,hazard
for i in range(6):sprite(hazard(rock,i))
for course,group in [('BAJA',12),('DVAL',9),('GEOR',12),('MICH',12)]:
    for size in range(6):sprite(obs(course,group,size))
for i in range(6):sprite(hazard(barricade,i))
# A shallow pool has a dark edge, reflected sky and broken highlights.
from hazards import pool
for i in range(6):sprite(pool(i))
table('sizeid',[2*round(i/3) for i in range(16)])
table('decor',[28+i*12 for i in range(4)])

for j in range(2):table('src'+str(j),[a>>(8*j) for a,w,h in records])
table('widths',[w for a,w,h in records]);table('heights',[h for a,w,h in records])
assert len(blob)<=0x900
blob=blob.ljust(0x900,b'\0')+masks
print('sprite bytes',len(blob))
(out/'sprites').write_bytes(blob)
asm.close()
# Pack each gauge as twelve (address, xor mask) triples per angle.
needles=bytearray()
for dial in range(2):
    for n in range(17):
        angle=math.radians(155+(11.2 if dial==0 else 14)*n)
        used=set()
        for j in range(12):
            x=(42 if not dial else 65)+round((j+1)*.73*math.cos(angle))
            y=31+round((j+1)*1.13*math.sin(angle))
            a=(0x5b80 if y<26 else 0x6b80)+(y%26)*40+x//4
            needles.extend([a&255,a>>8,0 if (x,y) in used else 3<<(6-2*(x%4))])
            used.add((x,y))
(out/'needles').write_bytes(needles)
(out/'copy.asm').write_text('        lda (src),y\n        sta (dst),y\n        iny\n'*40)
# Roadside posts move down the screen as distance increases.
(out/'phase').write_bytes(bytes(128 if (round(390/(y+4))+n)%8<4 else 0 for n in range(8) for y in range(42)))

# Only reachable gear/speed pairs are stored. Downshift and upshift
# thresholds in transmission.asm determine the four non-overlapping bands.
(out/'revs').write_bytes(bytes(2+round(ratio*s) for lo,hi,ratio in
    [(0,18,.70),(14,34,.36),(28,54,.22),(46,77,.117)] for s in range(lo,hi)))
(out/'speedstep').write_bytes(bytes(round(16*s/76) for s in range(77)))
