from pathlib import Path
from PIL import Image, ImageDraw, ImageOps
import random
out = Path('gen')
out.mkdir(exist_ok=True)
ram = bytearray(512*1024)
far = Image.open('forest.png').convert('RGB').resize((512,192), Image.LANCZOS).quantize(224)
ram[0x18000:0x30000] = bytes(p+32 for p in far.getdata())
colors = ['342a2b','63412f','925c38','be8850','e7b367','384530','57623c','808448','a5a558','e5cd77','bd4434','f7e3ac','805349','e2af79','6a3434','232835']
pal = Path('sprites/rumcajs.pal').read_bytes()+bytes.fromhex(''.join(colors))+bytes(far.getpalette())
(out/'palette.bin').write_bytes(pal[:768].ljust(768,b'\0'))
ground = Image.new('L',(1024,112))
d = ImageDraw.Draw(ground)
rng = random.Random(223)
heights=[255]*128
for a,b,y in [(0,144,157),(168,248,144),(272,344,135),(368,456,150),(488,568,139),(592,648,125),(672,744,137),(776,848,150),(872,1024,144)]:
    heights[a//8:b//8]=[y]*((b-a)//8)
    t=y-80
    d.rectangle((a,t,b-1,111),fill=17)
    for x in range(a+3,b-3,8):
        v=rng.randrange(2,7)
        d.line((x,t+3,x+v,t+14,x-2,t+24,x+1,111),fill=rng.choice([16,18,19]),width=2)
    d.rectangle((a,t,b-1,t+3),fill=23)
    d.line((a,t,b-1,t),fill=25)
    for x in range(a+4,b-4,9):
        d.line((x-2,t-3,x,t,x+2,t-4),fill=22)
        if rng.randrange(4)==0:
            d.line((x,t-1,x,t-7),fill=21)
            d.ellipse((x-2,t-9,x+2,t-6),fill=rng.choice([26,27]))
# A crooked woodland cottage marks the finish.
d.rounded_rectangle((948,27,1002,64),5,fill=16)
d.rectangle((951,30,999,63),fill=29)
d.rectangle((986,7,991,28),fill=18)
d.polygon([(937,32),(965,4),(978,9),(1008,33),(981,29),(956,33)],fill=30)
d.line([(938,30),(965,3),(978,8),(1008,31)],fill=26,width=3)
d.rounded_rectangle((970,40,982,64),5,fill=17)
d.rectangle((954,40,964,51),fill=16)
d.rectangle((956,42,962,49),fill=25)
d.point((979,53),fill=25)
d.rectangle((14,55,17,76),fill=17)
d.polygon([(4,51),(23,51),(29,56),(23,61),(4,61)],fill=16)
d.line((8,56,22,56,19,53),fill=25)
ram[0x30000:0x4c000]=ground.tobytes()
raw=Path('sprites/rumcajs.bin').read_bytes()
for i in range(32):
    start=(i%16)*3584
    im=Image.frombytes('L',(56,64),raw[start:start+3584]).resize((32,32),Image.NEAREST)
    if i>=16: im=ImageOps.mirror(im)
    start=0x4c000+1024*i
    ram[start:start+1024]=im.tobytes()
banner=Image.new("L",(128,24))
bd=ImageDraw.Draw(banner)
bd.rounded_rectangle((0,0,127,23),4,fill=16,outline=25)
bd.text((19,1),"HOME IN THE WOODS",fill=27)
bd.text((16,12),"FIRE TO PLAY AGAIN",fill=25)
ram[0x54000:0x54c00]=banner.tobytes()
for i in range(2):
    start=0x7e000+i*16
    ram[start:start+10]=bytes([0x62,0x88,191,0,192*i,0,0,1,16,255])
(out/'height.bin').write_bytes(bytes(heights))
load=[]
for i in range(128):
    chunk=ram[i*4096:i*4096+4096]
    if 0x18 <= i <= 0x54 or i == 126:
        name='gen/b%02x.bin'%i
        Path(name).write_bytes(chunk)
        load.append(' org banknum\n dta %d\n org $a000\n ins "%s"\n ini upload'%(i,name))
(out/'load.asm').write_text('\n'.join(load)+'\n')
