"""Wide-pixel poster and instruments for Kwantowe Atari."""
from PIL import Image,ImageDraw
from pathlib import Path
import random
out=Path(__file__).parent
font=dict(D='1e11111111111e',U='1111111111110e',P='1e11111e101010',L='1010101010101f',I='07020202020207',C='0f10101010100f',A='0e11111f111111',T='1f040404040404',O='0e11111111110e',R='1e11111e141211',S='0f10100e01011e',E='1f10101c10101f',V='11111111110a04',M='111b1515111111')
def glyph(c):
    return [format(n,'03b' if c=='I' else '07b' if c=='W' else '05b') for n in bytes.fromhex(font[c])]
def rect(x,y,r,b,c):d.rectangle((x,y,r,b),fill=c)
def poly(c,*pts):d.polygon(pts,fill=c)
def line(c,*pts):d.line(pts,fill=c)
def dot(x,y,c):d.point((x,y),fill=c)
def oval(x,y,r,b,c):d.ellipse((x,y,r,b),fill=c)
im=Image.new('L',(160,120))
d=ImageDraw.Draw(im)
font.update(K='11121418141211',W='41414949492a22',N='11191915131311')
for dx,dy in [(0,0)]:
    xx=4
    for ch in 'KWANTOWE ATARI':
        if ch==' ':
            xx+=5
            continue
        for j,row in enumerate(glyph(ch)):
            for i,v in enumerate(row):
                if v=='0':continue
                for a in range(3):
                    y=3+3*j+a
                    x=xx+2*i+dx+(24-y)//11
                    c=1 if dy else 3 if ch in 'ATRI' and xx>92 else 2
                    rect(x,y+dy,x+1,y+dy,1 if y in (14,23) else c)
        xx+=len(row)*2+1
for i in range(3):
    rect(2+i*6,28+i*2,157-i*6,28+i*2,1)
    rect(62+i*6,28+i*2,97-i*6,28+i*2,3)
# Agent in profile, raised collar and windblown ponytail.
def spy():
    poly(2,(24,48),(17,40),(11,40),(6,46),(4,63),(0,73),(7,66),(10,56),(9,68),(2,82),(9,75),(14,63),(17,50),(23,53))
    line(0,(6,58),(10,47),(15,45),(18,48))
    poly(0,(17,44),(21,42),(25,48),(20,54))
    line(1,(18,43),(21,46),(22,49))
    # neck, cheek, nose, jaw
    poly(1,(29,61),(38,45),(45,47),(48,57),(47,62),(51,69),(48,70),(48,74),(46,81),(40,81),(36,79),(37,89),(23,83),(28,72))
    poly(0,(31,67),(40,81),(36,80),(36,87),(26,82))
    poly(2,(30,68),(35,78),(30,74))
    poly(2,(18,75),(20,65),(18,56),(19,49),(23,41),(30,36),(38,36),(45,39),(49,45),(50,52),(48,56),(46,51),(42,49),(36,59),(31,65),(29,73),(24,80),(26,71))
    poly(0,(25,62),(35,47),(41,43),(35,50),(26,65),(21,69))
    line(1,(24,47),(29,41),(36,39))
    line(0,(40,47),(45,46),(48,50))
    line(2,(41,51),(40,56),(36,62),(36,71))
    # eyebrow and lashes
    poly(0,(39,58),(44,55),(47,57),(44,57))
    poly(0,(39,60),(44,62),(47,61),(45,65),(42,63))
    dot(44,63,3)
    line(0,(46,69),(48,70))
    line(2,(43,73),(46,72),(48,73))
    line(0,(44,74),(47,74))
    line(2,(45,76),(47,75))
    oval(30,61,33,68,1)
    line(0,(31,64),(32,64),(32,66))
    rect(31,69,32,72,3)
    # gloss and seam on the catsuit
    poly(0,(22,78),(37,86),(39,94),(49,104),(52,113),(4,113),(12,96),(20,87))
    line(1,(21,78),(37,86),(39,94),(48,103),(51,110))
    line(1,(23,84),(34,89),(36,95))
    poly(1,(5,110),(12,95),(20,88),(27,91),(18,92),(12,99))
    poly(1,(15,107),(20,97),(26,95),(21,99))
    line(1,(38,97),(43,106),(44,112))
    for j in range(4):dot(34+j,96+3*j,1)
    line(3,(5,112),(26,112),(32,110))
spy()
rng=random.Random(652)
for y in range(35,114):
    for x in range(52):
        c=im.getpixel((x,y))
        if not c:continue
        far=x<24 or y>84
        if far or (x+y//3)%12<2:
            if rng.randrange(10)<(4 if far else 1):continue
            c=3
        if c==2:c=3
        dot(159-x,y,c)
for i in range(122):
    x,y=rng.randint(104,158),rng.randint(38,111)
    if x<121 or x>142 or y>86:
        if not im.getpixel((x,y)):dot(x,y,3)
# Quantum orbits
import math
for angle in [0,1.05,-1.05]:
    for k in range(196):
        u=math.cos(k*math.pi/98)*20
        v=math.sin(k*math.pi/98)*6
        x=round(80+u*math.cos(angle)-v*math.sin(angle))
        y=round(57+1.12*(u*math.sin(angle)+v*math.cos(angle)))
        dot(x,y,3)
oval(77,52,83,62,3)
oval(78,53,80,56,1)
for x,y in [(61,55),(89,73),(88,39)]:
    oval(x-1,y-2,x+1,y+2,1)
# Computer plinth and light trails
for x in [51,54,104,108]:
    rect(x,82,x,100,3)
for y in (105,109,112):
    rect(54+(y-105),y,106-(y-105),y,3)
for i in range(3):
    poly([3,0,1][i],(60+i,74+i*2),(100-i,74+i*2),(108-i,106-i*2),(52+i,106-i*2))
poly(0,(62,79),(98,79),(99,86),(61,86))
for x in range(63,89,2):line(1,(x,80),(x-1,84))
rect(92,81,96,82,1)
dot(97,84,2)
poly(0,(61,88),(99,88),(102,100),(58,100))
for j in range(4):
    for x in range(62-j//2,94,3):
        rect(x,89+2*j,x+1,89+2*j,1)
    rect(97,89+3*j,99,90+3*j,1)
rect(69,98,86,98,1)
rect(58,103,102,103,0)
poster=Image.new('RGB',im.size)
for y in range(120):
    palette=[(0,0,0),(26,68,138),(196,232,255),(98,242,132)] if y<34 else [(0,0,0),(175,213,247),(245,83,38),(91,235,102)]
    for x in range(160):poster.putpixel((x,y),palette[im.getpixel((x,y))])
poster.save(out/'title.png')
# brass dashboard
im=Image.new('L',(160,24))
d=ImageDraw.Draw(im)
rect(0,1,159,22,1)
rect(1,2,158,2,2)
rect(1,20,158,20,2)
rect(2,3,157,19,0)
for x in [18,69,90,141]:
    rect(x,3,x,19,1)
    for y in [4,18]:dot(x,y,2)
for x in (43,115):
    rect(x-1,5,x+26,18,1)
    rect(x,6,x+25,6,2)
    rect(x,7,x+25,16,0)
    rect(x+1,17,x+24,17,2)
small={'P':'65644','O':'75557','Z':'71247','I':'72227','M':'57755','R':'65655','U':'55557','C':'74447','H':'55755','Y':'55222'}
def label(x,word):
    for c in word:
        for i,v in enumerate(small[c]):
            for j in range(3):
                if int(v)&(4>>j):rect(x+j,7+i*2,x+j,8+i*2,2)
        x+=4
label(19,'POZ')
rect(31,7,31,16,2)
label(33,'O')
# Five columns, two shoulders and a recessed centre stroke.
for j,row in enumerate(('10001','11011','10101','10001','10001')):
    for i,bit in enumerate(row):
        if bit=='1':rect(37+i,7+j*2,37+i,8+j*2,2)
rect(42,7,42,16,0)
label(93,'RUCHY')
# copper portrait
oval(0,0,17,23,0)
oval(1,1,16,22,1)
oval(2,2,15,21,0)
poly(2,(5,15),(6,6),(12,5),(14,12),(13,16),(10,16),(9,20),(5,18))
poly(1,(2,17),(3,7),(7,3),(11,3),(14,7),(11,6),(8,11),(6,12),(6,16))
line(2,(3,10),(5,6),(8,4))
line(0,(8,9),(12,10),(11,11))
line(1,(11,14),(13,14))
line(0,(7,14),(10,17))
dot(6,13,3)
# mini 800XL
rect(72,5,87,17,2)
rect(73,5,86,9,1)
for x in range(74,83,2):rect(x,6,x,8,0)
rect(73,11,86,16,0)
for y in [12,14]:
    for x in range(74,84,2):dot(x,y,2)
    dot(85,y,3)
rect(76,15,81,15,1)
rect(74,18,85,18,3)
for x in (144,149,154):
    for y in range(5,18):
        u=x+(17-y)//5
        rect(u,y,u+1,y,3 if x==144 else 1)
pal=[(0,0,0),(104,56,16),(232,184,96),(96,208,64)]
panel=Image.new('RGB',im.size)
panel.putdata([pal[v] for v in im.getdata()])
assert all(panel.crop((x,8,x+24,16)).getbbox() is None for x in (44,116))
assert all(len(poster.crop((0,y,160,y+1)).getcolors())<=4 for y in range(120))
panel.save(out/'panel.png')
proof=Image.new('RGB',(160,152))
proof.paste(poster)
proof.paste(panel,(0,128))
proof.resize((960,456),0).save(out/'poster-preview.png')
