"""Wide-pixel poster and instruments for Duplicators."""
from PIL import Image,ImageDraw
from pathlib import Path
import random
out=Path(__file__).parent
font=dict(D='1e11111111111e',U='1111111111110e',P='1e11111e101010',L='1010101010101f',I='07020202020207',C='0f10101010100f',A='0e11111f111111',T='1f040404040404',O='0e11111111110e',R='1e11111e141211',S='0f10100e01011e',E='1f10101c10101f',V='11111111110a04',M='111b1515111111')
def glyph(c):
    return [format(n,'03b' if c=='I' else '05b') for n in bytes.fromhex(font[c])]
def rect(x,y,r,b,c):d.rectangle((x,y,r,b),fill=c)
def poly(c,*pts):d.polygon(pts,fill=c)
def line(c,*pts):d.line(pts,fill=c)
def dot(x,y,c):d.point((x,y),fill=c)
def oval(x,y,r,b,c):d.ellipse((x,y,r,b),fill=c)
im=Image.new('L',(160,120))
d=ImageDraw.Draw(im)
# Sloped chrome logotype with solid bevel and undercut.
for i in range(3):
    rect(3,30+2*i,156,30+2*i,1)
    rect(13+i*5,30+2*i,146-i*5,30+2*i,2)
for dx,dy,col in [(1,4,1),(0,2,1),(0,0,2)]:
    xx=4
    for char in 'DUPLICATORS':
        for j,row in enumerate(glyph(char)):
            for i,ch in enumerate(row):
                if ch=='0':continue
                for a in range(3):
                    y=3+j*3+a
                    x=xx+i*2+dx+(24-y)//7
                    k=col if dy else (3 if y<6 or y==16 else 1 if y in (13,14) else 2)
                    rect(x,y+dy,x+2,y+dy,k)
        xx+=9 if char=='I' else 14
rng=random.Random(71)
# bulkheads recede towards the transfer field
for flip in [False,True]:
    for x in [1,6,9,13,16]:
        line(1,(x,106),(x,60),(x+12,37),(x+16,37))
    for y in range(62,95,5):
        rect(2,y,4,y+2,1)
    for x in [21,25,30,58,62]:
        line(1,(x,80),(x,48),(x+5,38))
    for x in range(10,67,4):
        rect(x,106,x+2,107,1)
        line(1,(x,109),(x-10,117))
    for x in range(30):
        dot(rng.randrange(5,68),rng.randrange(39,87),1)
    im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    d=ImageDraw.Draw(im)
# Insectoid face behind the two helmets
for side in range(2):
    poly(1,(80,39),(72,42),(69,49),(60,41),(65,56),(70,62),(73,70),(80,76))
    poly(0,(64,49),(72,52),(79,59),(78,64),(70,60))
    poly(3,(67,53),(75,56),(77,60),(72,59))
    rect(73,54,73,58,0)
    line(3,(63,38),(66,44),(73,49))
    line(3,(70,41),(75,45),(77,51))
    poly(3,(71,62),(76,66),(76,70),(74,75),(74,68))
    line(1,(68,64),(70,72),(74,77))
    im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    d=ImageDraw.Draw(im)
# Power exchange and arrows
for x in [71,78,85]:
    for y in range(8):
        u=x+y//2
        rect(u,82+y,u+2,82+y,3)
        rect(u,97-y,u+2,97-y,3)
for y in [79,100]:
    rect(68,y,91,y,1)
# suit template: helmet rim, recessed visor, cheek vents, comms and shoulder plates
def suit():
    poly(0,(7,104),(13,85),(24,77),(21,54),(27,43),(37,38),(49,39),(59,49),(62,62),(59,76),(54,86),(64,93),(68,106))
    poly(1,(11,103),(14,87),(32,76),(46,76),(63,94),(66,105))
    poly(2,(24,78),(34,80),(42,92),(45,104),(12,104),(16,87))
    poly(0,(14,101),(18,89),(26,84),(34,87),(39,96),(39,105),(36,105),(36,98),(32,90),(25,87),(19,93))
    poly(1,(17,104),(21,92),(26,89),(32,92),(35,104))
    for y in range(94,103,4):rect(22,y,31,y+1,2)
    poly(0,(39,82),(47,86),(50,103),(45,103))
    poly(2,(49,88),(53,86),(61,95),(63,103),(54,100))
    line(1,(54,90),(58,96),(60,101))
    poly(2,(24,70),(24,57),(28,47),(35,42),(45,41),(53,44),(58,51),(60,60),(58,71),(54,84),(48,88),(38,82),(30,78))
    poly(1,(25,63),(26,53),(33,46),(40,43),(34,50),(32,60),(36,73),(45,84),(30,78))
    line(0,(31,49),(39,44),(49,45),(55,50))
    line(3,(36,48),(42,45),(48,46))
    poly(0,(35,61),(40,55),(58,53),(61,56),(59,69),(54,72),(42,70))
    poly(1,(38,62),(43,57),(59,55),(56,60),(45,66))
    poly(3,(47,57),(54,56),(48,60),(43,62))
    line(3,(57,59),(56,62),(54,64))
    line(2,(40,53),(51,50),(57,51))
    poly(1,(39,70),(45,73),(49,81),(54,78),(51,85),(47,85))
    poly(0,(49,75),(56,71),(55,78),(52,81))
    for x in [50,52,54]:rect(x,74,x,77,2)
    rect(23,58,33,74,0)
    rect(24,60,32,72,2)
    rect(25,62,31,71,1)
    rect(26,63,29,69,0)
    rect(27,64,28,67,3)
    line(0,(23,61),(20,61),(20,43))
    line(2,(21,60),(21,45))
    rect(20,41,21,43,3)
    line(0,(29,74),(30,79),(45,90),(48,101))
    line(3,(17,87),(23,81),(27,81))
    for x in [34,36,38]:rect(x,52,x,55,0)
suit()
for y in range(37,106):
    for x in range(8,68):
        v=im.getpixel((x,y))
        if v==2 and y<74 and (x+y)%3==0:v=1
        if v==2 and y<63:v=3 if y%3 else 0
        if v and y<48 and rng.randrange(3)==0:v=0
        dot(159-x,y,v)
for i in range(80):
    x,y=rng.randrange(93,149),rng.randrange(37,75)
    if im.getpixel((x,y))==0:dot(x,y,3)
for x in (4,93):
    rect(x,105,x+62,106,1)
    rect(x+3,105,x+59,105,3)
    rect(x+6,108,x+56,109,1)
    for j in range(10):rect(x+12+j*4,111,x+13+j*4,112,3)
for y in (62,64,66):
    rect(94,y,150,y,3 if y==64 else 1)
rect(0,116,159,119,0)
poster=Image.new('RGB',im.size)
for y in range(120):
    if y<36:
        pal=[(0,0,0),(24,64,144),(104,188,248),(240,248,255)]
    else:
        pal=[(0,0,0),(24,56,112),(248,125,83),(96,232,72) if y<78 else (96,212,248)]
    for x in range(160):poster.putpixel((x,y),pal[im.getpixel((x,y))])
poster.save(out/'title.png')

# brass dashboard
im=Image.new('L',(160,24))
d=ImageDraw.Draw(im)
rect(0,1,159,22,1)
rect(1,2,158,2,2)
rect(1,20,158,20,2)
rect(2,3,157,19,0)
for x in [20,69,90,141]:
    rect(x,3,x,19,1)
    for y in [4,18]:dot(x,y,2)
for x in (43,115):
    rect(x-1,5,x+26,18,1)
    rect(x,6,x+25,6,2)
    rect(x,7,x+25,16,0)
    rect(x+1,17,x+24,17,2)
small={'L':'44446','E':'74647','V':'55552','M':'57755','O':'75557','S':'74217'}
def label(x,word):
    for c in word:
        for i,v in enumerate(small[c]):
            for j in range(3):
                if int(v)&(4>>j):rect(x+j,7+i*2,x+j,8+i*2,2)
        x+=4
label(22,'LEVEL')
label(93,'MOVES')
# badge with miniature helmet
oval(2,0,18,23,0)
oval(3,1,17,22,1)
oval(4,2,16,21,0)
oval(5,3,15,19,2)
poly(1,(5,10),(6,6),(10,4),(8,9),(9,14),(12,19),(5,17))
poly(0,(8,10),(10,8),(16,7),(15,12),(12,13))
line(3,(10,10),(14,9))
rect(5,10,7,15,0)
rect(6,11,6,13,2)
for x in (11,13):rect(x,15,x,17,0)
for x in (72,83):
    oval(x,6,x+5,16,1)
    oval(x+1,7,x+4,15,0)
    rect(x+2,9,x+3,13,3)
for i in range(4):
    rect(78+i//2,8+i,79+i//2,8+i,2)
    rect(78+i//2,15-i,79+i//2,15-i,2)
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
