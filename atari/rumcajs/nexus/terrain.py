from pathlib import Path
import random,re
from cave import wall_tile,CAP

lua=(Path(__file__).resolve().parents[1]/'insp/neatonexus/game.lua').read_bytes().decode('latin1')
defs=[[[[int(n) for n in group.split(',')] for group in row.split(';')] for row in tile.split('$')] for tile in re.search(r'tiledata=split\(\s*"([^"]+)',lua)[1].split('!')]

from underground import decorate

def rasterize(blocks, area=None):
    m=bytearray(32768)
    def put(x,y,v):
        if 0<=x<256 and 0<=y<128:m[y*256+x]=v
    for b in blocks[1:]:
        k,x,y=b[:3];x-=1;y-=1
        w,h=b[3:] if len(b)==5 else (1,1)
        if not k or k>=64:continue
        if k==20:  # Carve a passage through previously drawn terrain.
            for j in range(h):
                for i in range(w):put(x+i,y+j,0)
            continue
        rng=random.Random(x+y+2);td=defs[k-1]
        # Both metal-wall brushes now lay continuous courses of cave stone.
        # World-space phases keep adjacent rectangles joined at their seams.
        if k in (8,9):
            for j in range(h):
                for i in range(w):
                    tile=wall_tile(x+i,y+j)
                    if k==9 and j==0 and w>1 and h>1:
                        tile=CAP[0 if i==0 else 2 if i==w-1 else 1]
                    put(x+i,y+j,tile)
            continue
        # Match drawbricks' placement order, top caps, large bricks and infill.
        if k in (1,16,17,18):
            def get(a,b):return m[b*256+a] if 0<=a<256 and 0<=b<128 else 0
            if len(td)==1 and len(td[0])==1:
                for j,v in enumerate(td[0][0][:w]):put(x+j,y,v)
                continue
            for j in range(h):
                for i in range(w):put(x+i,y+j,0)
            if w>1 and h>1:
                if len(td)>2:
                    for i in range(w):put(x+i,y,td[2][-1 if i==w-1 else min(i,1)][0])
                for _ in range(w*h//(16 if len(td[1])>1 else 1)+1):
                    a=x+rng.randrange(w-1);b=y+rng.randrange(h-1)
                    if not any(get(a+j%2,b+j//2) for j in range(5)):
                        for j,v in enumerate(rng.choice(td[0])):put(a+j%2,b+j//2,v)
                if len(td[1])>1:
                    for _ in range(w*h+1):
                        a=x+rng.randrange(w-1);b=y+rng.randrange(h-1);dy=rng.randrange(2);dx=1-dy
                        if get(a,b) or get(a+dx,b+dy):continue
                        for j in range(3+rng.randrange(3)):
                            put(a,b,td[1][dy][min(j,1)]);a+=dx;b+=dy
                            if a==x+w or b==y+h or get(a,b):break
                        put(a-dx,b-dy,td[1][dy][2])
            for i in range(w):
                for j in range(h):
                    if not get(x+i,y+j):put(x+i,y+j,rng.choice(td[1][-1]))
            continue
        for j in range(h):
            for i in range(w):
                row=td[-1 if j==h-1 else min(j,1,len(td)-1)]
                v=rng.choice(row[-1 if i==w-1 else min(i,1,len(row)-1)])
                if v:put(x+i,y+j,v)
    return decorate(m,area) if area in (1,2,3) else m
