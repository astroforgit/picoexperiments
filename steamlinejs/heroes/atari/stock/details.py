from random import Random
from PIL import Image, ImageDraw

"""Small indexed tiles for the stock edition. Each glyph is one ANTIC pixel."""
def glyph(lines,width):
    result=[]
    for row in lines.split():
        assert len(row)<=width,row
        result.extend('.gw+'.index(c) for c in row.center(width,'.'))
    return result

rock=glyph("""
................
.......w........
......wgg.......
.....wg+g..w....
....wg++g.wg....
...g.+++.wg+g...
..wgg.+.gg++g...
.g++g.g.+++g.g..
..+++..++..++...
................
""",16)

# Silhouettes face into the field. Reserve the top row for the team bar.
soldier="""
....wwwww.....
...wgggggw..w.
..wwwwwwww.ww.
....wg.g..ww..
..ww+ggw.gw...
.wg+w+++wg....
..wwgggw......
...ww.ww......
..ww...www....
"""
spear="""
.....www....w.
....wwggw..ww.
...wwwwwww..g.
.....g.g....g.
..www+gw..wwg.
.wg+gw++ww..g.
.w+w+wgg....g.
..www.ww....g.
..ww...www..g.
"""
knight="""
..gggwww......
.g..wwwww...w.
....w.+.+w..w.
..wwwggww..ww.
.wwgww+www..w.
.wgggw++w.wgww
.wwgwgggg...g.
..www.ww......
..ww...www....
"""
bow="""
.....www..w...
....w++ww..w..
...w+wg.g...w.
..w++wgg....gw
....wwwwgggggw
...w+wg+++..w.
..++wggg...w..
.++ww..ww.w...
..ww...www....
"""
rider="""
....www.....w.
...wg.g...ggw.
...wwgg..ww.ww
..w+wwwww+www.
.wwww+wwwww...
w.wg+wg++ww...
..ww.w..ww....
.w..w...w.w...
.ww....ww..w..
"""
mage="""
....www....gw.
...w++ww..w+w.
..wwwwwww..g..
....g.g....g..
...wwgw..wwg..
..w+w+wgw..g..
..w+gg+w...g..
.w++w++w...g..
.wwwwwwww..g..
"""
beast="""
..g......g....
..gg.ggggg....
...ggggggg....
..gw.g.ggg.g..
.ggggggggggg..
..wwgg++gg..g.
....g+.ggg..g.
...gg....gg...
..ww....ww....
"""
wolf="""
...g.g........
..ggggg....gg.
.gw.g+ggggg..g
ggggggggggg...
.ww.g++gg+gg..
...gggggg.gg..
...gg..g..gg..
..gg..g..gg...
.ww.....ww....
"""
bat="""
.ggg......ggg.
gg+gg....gg+gg
g+++gggggg+++g
g+g+gwggwg+g+g
.g.g.gggg.g.g.
.....gwwg.....
....gg++gg....
...g..gg..g...
.....g..g.....
"""
bones="""
....wwggg.....
...wgggggg....
...g..g..g....
....gg.gg.....
..g..ggg..g...
.g.wggggwg.g..
.g...gg....g..
....g..g......
...gg..gg.....
"""
ogre="""
.....wgggg....
....ggggggg...
...g..g.ggg...
...ggggggggg..
.gggwwggg+ggg.
gg.ggggggg.gg.
gg..g+++gg..g.
...ggg..ggg...
..wwg...wwg...
"""
hood="""
..wg...gggg...
.g+g..gg++gg..
..g..gg....gg.
..g..g.w.w..g.
..g...gggggg..
..ggggg++g+gg.
..g..g+ggg++g.
..g.g++g+g++gg
..g.gggggggggg
"""
nymph="""
.....ggg......
....gwwggg....
...gw.wgggg...
....wwgg..gg..
..gg+ggwg..gg.
.g..gggg.g....
...gg+gg..gg..
..gg++g+gg....
..gwwgggggg...
"""

def fighter(i):
    base=[soldier,spear,knight,bow,bow,rider,rider,mage,mage,mage,
          beast,wolf,bat,bones,ogre,bones,ogre,hood,bat,wolf,hood,beast,hood,nymph,ogre][i]
    rows=base.split()
    # Distinct crests, weapons and headgear for related troop classes.
    if i==4: rows[:2]=['..gggwww..w...','.g..wwwww..w..']
    if i==6: rows[:2]=['.gggwww.....w.','...ww+ww..ggw.']
    if i==7: rows[:3]=['.....wg....w..','....wwww..www.','....wwww...w..']
    if i==9: rows[:2]=['..ggwww....ww.','....w++w..wgw.']
    if i==14: rows[:3]=['.....gggg.....','....g++ggg....','....w.g.wg....']
    if i in (15,22):
        for j,c in enumerate([3,2,1,1,0,1,1,2,3]):
            rows[j]=rows[j][:c]+'w'+rows[j][c+1:]
    if i==18: rows[:2]=['..g........g..','.gg.g....g.gg.']
    if i==19: rows[:2]=['..ggggg.......','.gg+gggg...gg.']
    if i==20: rows[:3]=['.......gggg...','......gwwggg..','...g.gw.g.wgg.']
    if i==21: rows[:3]=['.gg......gg...','..gg.ggggg....','...gwgggwgg...']
    if i==24:
        for j,c in enumerate(['.w.','w+w','.g.','.g.','.g.','.g.','.g.','.g.','.g.']):
            rows[j]=c+rows[j][3:]
    return [0]*16+glyph(' '.join(rows),16)+[0]*32

def margins(board):
    # Dense silhouettes around the edge of the clearing. Dark branches
    # never cross onto a playable hex.
    for y in range(20):
        for x in range(20):
            for side in (0,1):
                u=(y+side*7)%20
                ink=0
                for cx,base,h in [(3,17,17),(14,10,9),(10,22,14)]:
                    k=base-u
                    if k>0 and k<=h:
                        half=int((h-k)*.38)+(k%4==1)
                        if abs(x-cx)<=half:
                            ink=3 if (x+u)%5 or k%4 else 0
                            if x==cx-half and k%4==1: ink=1
                if u in (17,18) and x%7<3:ink=3
                board.putpixel((159-x if side else x,20+y),ink)

# Native 160 x 64 scenery. Coordinates describe the same landmarks and
# routes as the full-color campaign, snapped to ANTIC character boundaries.

class Landscape:
    def __init__(self,w=160,h=64,bg=3):
        self.image=Image.new('L',(w,h),bg)
        self.draw=ImageDraw.Draw(self.image)
        self.rng=Random(81)
    def dot(self,x,y,c):
        self.draw.point((x,y),c)
    def line(self,pts,c):
        self.draw.line(pts,c)
    def box(self,x,y,r,b,c,edge=None):
        self.draw.rectangle((x,y,r,b),c,edge)
    def poly(self,pts,c,edge=None):
        self.draw.polygon(pts,c,edge)
    def pine(self,x,y,h,c=3,tip=1):
        self.line([(x,y),(x,y-h)],0)
        for k in (0,2,4):
            w=(h-k)//3
            if w<1:continue
            self.poly([(x-w,y-k-1),(x,y-h),(x+w,y-k-1)],c,0)
            self.line([(x-w+1,y-k-2),(x,y-h+1)],tip)
    def tower(self,x,y,h,w=3,spire=True):
        t=y-h
        self.box(x-w,t,x+w,y,2,0)
        self.box(x+w-2,t+1,x+w-1,y-1,1)
        self.line([(x,t+2),(x,t+3)],0)
        if spire:
            self.poly([(x-w-1,t),(x,t-w-2),(x+w+1,t)],1,0)
            self.line([(x-w+1,t-1),(x,t-w)],2)
        else:
            for i in range(-w,w+1,3): self.box(x+i,t-2,x+i+1,t,0)
    def arch(self,x,y,w,h,c=0):
        self.box(x-w,y-h+w,x+w,y,c)
        self.draw.ellipse((x-w,y-h,x+w,y-h+2*w),c)
    def road(self,pts,width=3):
        self.draw.line(pts,0,width+2)
        self.draw.line(pts,1,width)
        for (x,y),(u,v) in zip(pts,pts[1:]):
            n=max(abs(u-x),abs(v-y))
            for k in range(0,n,3):
                self.dot(x+(u-x)*k//n,y+(v-y)*k//n,2)
    def pixels(self):
        return list(self.image.getdata())

def courtyard(plots):
    a=Landscape()
    r=a.rng
    a.box(0,0,159,9,2)
    for x in range(-2,170,11):
        y=r.randrange(0,5)
        a.poly([(x-13,9),(x,y),(x+14,9)],1)
        a.poly([(x,y),(x+14,9),(x+3,7)],3)
        a.line([(x-3,y+3),(x,y),(x+2,y+2)],2)
    a.box(0,9,159,14,0)
    for x in range(0,160,3):a.pine(x,r.randrange(11,15),r.randrange(5,9))
    for x in range(0,156,6):
        a.box(x,11,x+4,12,1)
        a.box(x+2,13,x+6,14,1)
        a.line([(x,10),(x+2,10)],2)
    for x in (70,89):
        a.tower(x,14,8)
    a.box(74,5,85,14,1,0)
    a.arch(80,14,5,8,2)
    a.arch(80,14,4,7)
    for x in (78,80,82):a.line([(x,8),(x,10)],1)
    for x in range(5,141):
        for y in range(16,64,5):
            if r.random()<.05:a.dot(x,y,0)
    for x in (59,95):
        a.road([(x,15),(x,37)],3)
    a.road([(59,16),(95,16)],1)
    a.road([(25,37),(127,37),(140,47)],3)
    for x in (28,128):a.road([(x,24),(x,37)],1)
    for x in (41,115):a.road([(x,37),(x,59)],1)
    a.road([(78,37),(78,59)],3)
    a.road([(41,60),(115,60)],1)
    for y in range(15,64):
        x=145+abs((y-14)%30-15)//2-(y-14)//4
        a.line([(x-2,y),(159,y)],0)
        a.line([(x-2,y),(x,y)],1)
        if y%3==0:a.line([(x+1,y),(x+3,y)],2)
        k=r.randrange(x+4,160)
        a.line([(k,y),(k+r.randrange(2,7),y)],2 if y%4==0 else 3)
    for y in range(20,73,7):
        for x in range(0,27 if y<39 else 40,7):
            a.pine(x+r.randrange(4),y+r.randrange(4),r.randrange(8,16),0,3 if x%3 else 1)
        if y<41:a.pine(135,y,10)
        if y>=52:a.pine(127,y,13)
    for x in range(136,155,3):
        a.box(x,46,x+1,50,1)
        a.dot(x,46,2)
        if x%2==0:a.line([(x,50),(x,53)],1)
    for col,row in plots:
        x=col*4
        a.road([(x+1,row+19),(x+4,row+4),(x+23,row+4),(x+26,row+19),(x+1,row+19)],1)
        a.line([(x+11,row+12),(x+15,row+12)],2)
        a.line([(x+13,row+10),(x+13,row+14)],2)
    return a.pixels()

def building(kind,tier):
    a=Landscape(28,24)
    a.road([(1,19),(4,4),(23,4),(26,19),(1,19)],1)
    a.box(5,19,23,20,0)
    def roof(x,y,w,h):
        a.poly([(x-w,y),(x-w+4,y-h),(x+w-3,y-h),(x+w,y)],1,0)
        a.line([(x-w+4,y-h+1),(x+w-3,y-h+1)],2)
        for u in range(x-w+3,x+w-1,3):a.dot(u,y-1,0)
    def flag(x,y):
        a.line([(x,y),(x,y-4)],0)
        a.box(x+1,y-4,x+4,y-3,1)
        a.dot(x+1,y-4,2)
    if kind==0:
        a.box(6,11,22,19,2,0)
        a.box(18,12,21,18,1)
        roof(14,12,10,5)
        for x in (8,10,18,20):a.line([(x,14),(x,15)],0)
        a.tower(9,18,8+tier*2,3,tier>0)
        if tier:a.tower(20,18,8+tier*2,3,True)
        a.arch(14,19,2,5)
        flag(14,7)
    elif kind==1:
        a.box(6,11,21,19,1,0)
        for y in (13,15,17):a.line([(7,y),(20,y)],0)
        roof(13,11,10,4+tier)
        for x in (7,19):
            a.line([(x,12),(x,18)],2)
            if tier:a.tower(x+2,17,9+tier,2)
        for d,c in [(5,0),(4,2),(3,1),(2,0),(1,2)]:
            a.draw.ellipse((13-d,14-d,13+d,14+d),c)
        if tier==2:flag(13,5)
    elif kind==2:
        for x in (6,21):a.pine(x,18,11+tier*2)
        a.box(7,11,20,19,1,0)
        for y in (13,15,17):a.line([(7,y),(20,y)],0)
        a.poly([(4,13),(13,5),(23,13)],1,0)
        a.line([(6,12),(13,6),(21,12)],2)
        a.arch(13,19,2,6)
        for x in (9,17):a.box(x,14,x+1,15,2)
        for s in (-1,1):
            a.line([(13,7),(13+4*s,5),(13+5*s,2)],2)
            a.line([(13+2*s,6),(13+2*s,3)],2)
        if tier:a.tower(21,19,7+tier*2,2)
        if tier==2:a.tower(6,19,9,2)
    elif kind==3:
        a.box(6,12,21,19,2,0)
        roof(14,13,10,5)
        for x in (8,18):a.arch(x+1,17,1,3)
        if tier:a.tower(7,19,7+tier*2,2)
        if tier==2:a.tower(21,19,11,2)
        a.tower(14,19,12)
        a.arch(14,19,1,5)
        a.line([(14,0),(14,5)],2)
        a.line([(12,1),(16,1)],2)
    else:
        if tier:a.tower(8,19,7,3)
        if tier==2:a.tower(21,19,10,3)
        a.tower(14,19,10,4)
        a.box(9,9,19,12,1,0)
        for x in (11,14,17):a.dot(x,10,2)
        a.arch(14,19,1,4)
        a.draw.ellipse((17,0,21,4),2)
        a.draw.ellipse((16,0,20,3),3)
    return a.pixels()

pine=glyph("""
.......g........
......gg+.......
.....g+++.......
......g++.......
....g++++++.....
.....gg+++......
...g++++++++....
......gg+.......
.....+++gg......
................
""",16)
pillar=glyph("""
....wwggggg.....
.....wgggg......
......wg+.......
......wg+.......
......wg+.......
......wg+.......
.....wgggg......
....wggg+++.....
...gg+++++++....
................
""",16)
