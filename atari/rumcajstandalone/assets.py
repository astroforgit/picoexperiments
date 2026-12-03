from pathlib import Path
from PIL import Image, ImageDraw, ImageOps
import random
out = Path('gen')
out.mkdir(exist_ok=True)
ram = bytearray(512*1024)
far = Image.open('forest.png').convert('RGB').resize((512,192), Image.LANCZOS).quantize(208)
ram[0x18000:0x30000] = bytes(p+48 for p in far.getdata())
colors = ['342a2b','63412f','925c38','be8850','e7b367','384530','57623c','808448','a5a558','e5cd77','bd4434','f7e3ac','805349','e2af79','6a3434','232835']
enemy_palette = bytes.fromhex('18181c 353849 633c30 b4794a f7b996 e9ac45 17588b 2678a7 133954 e6e8ed fcf5dd 9298a0 ae3024 d74a27 6e562d f5cf63')
pal = Path('sprites/rumcajs.pal').read_bytes()+bytes.fromhex(''.join(colors))+enemy_palette+bytes(far.getpalette())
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
# Every frame occupies a 2 KiB slot; the blitter reads 40 x 44 bytes.
def put_frame(index, image):
    start = 0x4c000 + 2048*index
    ram[start:start+1760] = image.tobytes()

for i in range(16):
    start=i*3584
    im=Image.frombytes('L',(56,64),raw[start:start+3584]).resize((40,44),Image.NEAREST)
    put_frame(i, im)
    put_frame(i+16, ImageOps.mirror(im))

atlas=Image.open('sprites/opponents.png').convert('RGBA')
w,h=atlas.size
enemy_colors=[tuple(enemy_palette[n:n+3]) for n in range(0,48,3)]
def atlas_frame(atlas, columns, col, row, height):
    w,h=atlas.size
    tile=atlas.crop((col*w//columns,row*h//4,(col+1)*w//columns,(row+1)*h//4))
    bounds=tile.getchannel('A').point(lambda a: 255 if a>128 else 0).getbbox()
    tile=tile.crop(bounds)
    tile=tile.resize((round(height*tile.width/tile.height),height),Image.LANCZOS)
    indexed=Image.new('L',tile.size)
    indexed.putdata([0 if a<105 else 32+min(range(16),key=lambda j:
        sum((x-y)**2 for x,y in zip((r,g,b),enemy_colors[j]))) for r,g,b,a in tile.getdata()])
    im=Image.new('L',(40,44))
    im.paste(indexed,((40-tile.width)//2,42-height))
    return im

actions=Image.open('sprites/opponent-actions.png').convert('RGBA')
for row,height in enumerate([32,41,38,39]):
    for col in range(4):
        index=32+row*4+col
        im=atlas_frame(atlas,4,col,row,height)
        put_frame(index,im)
        put_frame(index+16,ImageOps.mirror(im))
    for col,pose_height in enumerate([height-4, height*2//3, height]):
        index=66+row*3+col
        im=atlas_frame(actions,3,col,row,pose_height)
        put_frame(index,im)
        put_frame(index+12,ImageOps.mirror(im))
banner=Image.new("L",(128,24))
bd=ImageDraw.Draw(banner)
bd.rounded_rectangle((0,0,127,23),4,fill=16,outline=25)
bd.text((19,1),"HOME IN THE WOODS",fill=27)
bd.text((16,12),"FIRE TO PLAY AGAIN",fill=25)
ram[0x6c000:0x6cc00]=banner.tobytes()
ram[0x6cc00:0x6cc0c]=bytes([0,17,17,0,17,25,25,17,0,17,17,0])
for i in range(2):
    start=0x7e000+i*16
    ram[start:start+10]=bytes([0x62,0x88,191,0,192*i,0,0,1,16,255])
(out/'height.bin').write_bytes(bytes(heights))
load=[]
for i in range(128):
    chunk=ram[i*4096:i*4096+4096]
    if 0x18 <= i <= 0x78 or i == 126:
        name='gen/b%02x.bin'%i
        Path(name).write_bytes(chunk)
        load.append(' org banknum\n dta %d\n org $a000\n ins "%s"\n ini upload'%(i,name))
(out/'load.asm').write_text('\n'.join(load)+'\n')
