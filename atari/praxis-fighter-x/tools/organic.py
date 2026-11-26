"""Bake the cartridge's indexed terrain into membranes, worm spans and watching eyes."""
from PIL import Image

LAND = (0x483044,0x33283c,0x56374d,0x74505e)
WATER = (0x153945,0x204a52,0x2f5c5c,0x204a52)
# 25..31: crevice, open water, deep flesh, fold, cuticle, nodule, spore.
MATERIALS = LAND + (0x251c30,0x20414b,0x503047,0x864858,0xb96e69,0xd59780,0x8ca895)
PIPE = {0x80,0x81,0x82,0x83,0x84,0x85,0x90,0x91,0x92,0x93,0x94,0x95,
        0xa0,0xa1,0xa2,0xa3,0xa4,0xa5,0xb0,0xb1,0xb2,0xb3,0xb4,0xb5,
        0xe9,0xea,0xf9,0xfa,0xfc,0xfd}
SPAN_TOP = {0xa3,0xa4,0x90,0x91}
SPAN_BASE = {0xb3,0xb4,0xb0,0xb1}
BARRELS = {0x8d,0x8e,0x9e,0x9f,0xae,0xaf,0xbe,0xbf,0xbd}
GILLS = {0x87,0x88,0x89,0x8a,0x8b,0x97,0x98,0x99,0x9a,0x9b,
         0xa8,0xa9,0xaa,0xab,0xb8,0xb9,0xba,0xbb}
WAVE = (0,0,1,1,2,2,1,1,0,0,-1,-1,-2,-2,-1,-1)


def membrane(x,y):
    # Warped, branching folds in a seamless 32-pixel repeat.
    a=(x+2*WAVE[y%16]+y//2)%16
    b=(y+WAVE[(x//2)%16]-x//2)%16
    if a==0 or (b==0 and a<7):
        return 22
    if a==1 or (b==1 and a<6):
        return 23
    if (a,b) in ((8,8),(8,9),(9,8)):
        return 23 if b==9 else 22
    return 21


def eye(tile,i,j,original):
    # Each large barrel cap is drawn in two 8-pixel halves. Interior caps
    # overlap the row above; the bottom pair forms only the socket underneath.
    if tile in (0xbe,0xbf,0xbd):
        return (25,27,28,23)[(i+j//2)%4] if original!=2 else 25
    small=tile in (0x8d,0x8e)
    u=i if small else i+(8 if tile in (0x9f,0xaf) else 0)
    dx=u-(4 if small else 8)
    dy=j-(3 if small else 4)
    # Almond-shaped lid, pale sclera, green iris and a vertical black pupil.
    span=(0,2,3,4,3,2,0,0) if small else (0,3,5,6,7,6,4,1)
    edge=span[j]-abs(dx)
    if edge<0:return 27 if original in (2,4) else 28
    if edge==0:return 25
    iris=1 if small else 3
    if abs(dx)<=iris:
        if dx==-1 and dy==-1:return 39
        if dx==0 and abs(dy)<=2:return 25
        return 31 if dx<=1 else 24
    return 30 if dy<1 else 29


def worm(c,along,cross,width):
    # Bow each annular groove around the cylindrical body. Dim the flanks
    # separately from the rings so a vertical worm reads across tile seams.
    center=width//2
    edge=min(cross,width-1-cross)
    bend=(cross-center)**2*5//max(1,center**2)
    ring=(along+bend)%13
    if c==2 or edge<1:
        return 25
    if edge<3:
        return 28 if ring in (2,3) else 27
    # A dark breathing pore with a pale lip appears on each second segment.
    pore_y=cross-(width*2//3+WAVE[(along//13)%16]//2)
    if along//13%2==0 and abs(pore_y)<=2 and 5<=ring<=9:
        dist=(ring-7)**2+2*pore_y**2
        if dist<=2:return 25
        if dist<=6:return 30 if pore_y<0 else 27
    # Lamprey-like mouths interrupt long runs. The lip and inward teeth
    # are part of the body texture and fit inside the existing pipe silhouette.
    mx=along%64-29
    my=cross-center
    mouth=mx*mx*3+my*my*2
    if width>=16 and mouth<=96:
        if mouth>=73:return 29 if my<0 else 27
        if mouth>=47:return 30 if my<1 else 28
        if (abs(mx)==2 and abs(my)==2) or (mx==0 and abs(my)==3):return 30
        return 25
    if ring in (0,12):
        return 27
    if ring in (1,2):
        return 30 if width//4<=cross<=center else 29
    if cross>width*3//4:
        return 27 if ring<6 else 28
    if (ring-6)**2+(cross-width//3)**2<9:
        return 30 if ring==5 and cross==width//3-1 else 29
    return 28


def organic_surface(image,tiles):
    cols=image.width//8
    rows=image.height//8
    assert len(tiles)==cols*rows
    def tile(col,row):
        return tiles[row*cols+col] if 0<=col<cols and 0<=row<rows else -1
    result=Image.new('L',image.size)
    src=image.load()
    dst=result.load()
    for row in range(rows):
        for col in range(cols):
            t=tile(col,row)
            top=next((r for r in range(row,row-3,-1) if tile(col,r) in SPAN_TOP),None)
            bottom=next((r for r in range(row,row+3) if tile(col,r) in SPAN_BASE),None)
            horizontal=top is not None or bottom is not None
            top=top if top is not None else (bottom-2 if bottom is not None else row)
            left=col
            while left>0 and tile(left,row) in (0x84,0x83,0x93,0x94,0x85,0x95,0xa5,0xb5,0xfc,0xfd,0xe9,0xea,0xf9,0xfa):
                left-=1
            right=col
            while right+1<cols and tile(right,row) not in (0x85,0x95,0xa5,0xb5,0xfd) and tile(right+1,row) in PIPE:
                right+=1
            width=(right-left+1)*8
            for j in range(8):
                y=row*8+j
                for i in range(8):
                    x=col*8+i;c=src[x,y]
                    if 17<=c<=20:
                        ink=c
                    elif c==16:
                        ink=membrane(x,y)
                    elif t in PIPE and c!=4:
                        ink=worm(c,x,y-top*8,24) if horizontal else worm(c,y,x-left*8,width)
                    elif t in BARRELS:
                        ink=eye(t,i,j,c)
                    elif t in GILLS and c!=4:
                        fold=(y+WAVE[x%16])%7
                        ink=(25,27,28,24,23,23,22)[fold]
                    elif c==4:
                        ink=26
                    elif t in (0xe4,0xe5,0xf3,0xf4,0xf5,0xf6) and c==3:
                        ink=18+(x+y)%2
                    elif c in (9,14):
                        ink=24 if (x+2*y)%7<3 else 23
                    else:
                        ink={2:25,3:27,5:23,11:28,13:24}.get(c,c)
                    dst[x,y]=ink
    return result
