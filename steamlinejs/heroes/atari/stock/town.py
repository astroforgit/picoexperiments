"""Pack the town sheets into the four ANTIC playfield inks."""
import subprocess

# The source is green-keyed, including the space between isolated towers.
# Quantize after area sampling to retain thin black contours.
def sample(asset, size, crop=None):
    cmd=['convert','art/town-'+asset+'.png']
    if crop:
        cmd+=['-crop',crop,'+repage','-fuzz','14%','-trim','+repage']
    cmd+=['-filter','Lanczos','-resize',size+'!','-depth','8','rgb:-']
    rgb=subprocess.check_output(cmd)
    return [3 if g>r*1.35 and g>56 else 2 if b>113 and g>129 else
            1 if r>114 and r>b*1.25 else 0
            for r,g,b in zip(rgb[0::3],rgb[1::3],rgb[2::3])]

def courtyard(plots):
    field=sample('valley','160x64')
    assert len(field)==160*64
    # Match the tiny wall, pine highlights and pier to the playfield grid.
    for x in range(20,146):
        if 67<=x<=92:continue
        for y in range(11,15):
            field[y*160+x]=0 if (x+y//2*3)%6==0 else 2
    for x in (70,88):
        stamp(field,160,x,1,"#gggg #ggg. #....")
    # Repeat the edge pines down the bank, leaving the lots uncluttered.
    for x,y in [(0,2),(9,6),(3,15),(13,22),(0,29),(6,39),(19,44),(0,48),(12,51)]:
        stamp(field,160,x,y,"""
            .....g.....
            ....g##....
            ...g####...
            ..g######..
            ....g##....
            ...g####...
            ..g######..
            .g########.
            ...g####...
            ..g######..
            .g########.
            g##########
            .....#.....
        """)
    for x,y in [(24,18),(22,38),(33,56),(127,19),(136,32),(126,51),(132,58)]:
        stamp(field,160,x,y,'g.#. .##g')
    for y in (21,28,35,42,58):
        stamp(field,160,153,y,'ww..w')
    stamp(field,160,141,50,'############ #g#gg#gg#gg# #g#gg#gg#gg# ############ ..#......#.. ..#......#..')
    for i in range(14):
        field[(38+i)*160+130+i: (38+i)*160+132+i]=[1,1]
    # The road only enters the outermost scanlines of a building tile.
    for x in range(58,98):field[16*160+x]=1
    for x in (58,97):
        for y in range(16,39):field[y*160+x]=1
    for x in range(40,132):field[38*160+x]=1
    for x in (40,78,115):
        for y in range(38,63):field[y*160+x]=1
    for x in range(40,116):field[62*160+x]=1
    for tx,y in plots:
        x=tx*4
        for j in range(22):
            if not (tx==16 and j==1):
                field[(y+j)*160+x:(y+j)*160+x+28]=[3]*28
        # A low stone foundation, with one centered construction cross.
        for j in range(8,19):
            w=8+(j-8)//4
            for i in range(-w,w+1):
                if abs(i)==w or j in (8,18):
                    field[(y+j)*160+x+13+i]=1
        for k in range(-2,3):
            field[(y+13)*160+x+13+k]=2
            field[(y+13+k)*160+x+13]=2
    return field

def stamp(data,stride,x,y,rows):
    for j,line in enumerate(rows.split()):
        for i,c in enumerate(line):
            if c!='.':data[(y+j)*stride+x+i]='#gw+'.index(c)

def building(kind,tier,field,plot):
    xs=(0,323,640,970,1294,1619)
    ys=(0,301,608,971)
    x,y=xs[kind],ys[tier]
    crop=f'{xs[kind+1]-x}x{ys[tier+1]-y}+{x}+{y}'
    w,h=[[(17,18),(22,20),(25,21)],
         [(19,17),(22,18),(25,20)],
         [(18,18),(22,20),(25,21)],
         [(13,19),(18,20),(22,21)],
         [(13,19),(15,20),(18,21)]][kind][tier]
    pixels=sample('buildings',f'{w}x{h}',crop)
    assert len(pixels)==w*h
    tile=[3]*(28*24)
    for j in range(h):
        start=(22-h+j)*28+(28-w)//2
        tile[start:start+w]=pixels[j*w:j*w+w]
    # At native size one lost pixel can turn a cross or bow into a blob.
    if kind==0:
        stamp(tile,28,13,4-tier,'#gggg# #ggg#+ #++#++')
        if tier==0:
            stamp(tile,28,5,10,'++++++++#++++++++ #ww#++#ww#++#ww#+ #ww####ww####ww## #wwwwwwwwwwwwwww# #www#wwwwwww#www# #www#wwwwwww#www#')
        if tier==2:
            stamp(tile,28,10,17,'ww###ww w#####w #w#w#w# #######')
    elif kind==1:
        stamp(tile,28,9,12-tier,"""
            ..#####..
            .#wwwww#.
            #ww###ww#
            #w#ggg#w#
            #w#g#g#w#
            #w#ggg#w#
            #ww###ww#
            .#wwwww#.
            ..#####..
        """)
    elif kind==2:
        stamp(tile,28,10,17,'ww####ww ww#gg#ww ww#gg#ww ww#gg#ww')
        stamp(tile,28,8,4-tier,'w.w......w.w www......www .#ww....ww#. ...ww..ww...')
    elif kind==3:
        stamp(tile,28,11,3-tier,'..w.. wwwww ..w.. ..w..')
        stamp(tile,28,12,16-tier,'.#. ### #w# ###')
    else:
        stamp(tile,28,17,3-tier,'.www. ww++. w+++. ww++. .www.')
    x,y=plot
    for j in (22,23):
        a=(y+j)*160+x*4
        tile[28*j:28*j+28]=field[a:a+28]
    if kind==1:tile[28:56]=[1]*28
    return tile
