"""Compile the cartridge's screen palette, tile palette passes and HUD glyphs."""
from PIL import Image
PICO=[0x000000,0x1d2b53,0x7e2553,0x008751,0xab5236,0x5f574f,0xc2c3c7,0xfff1e8,
      0xff004d,0xffa300,0xffec27,0x00e436,0x29adff,0x83769c,0xff77a8,0xffccaa,
      0x291814,0x111d35,0x422136,0x125359,0x742f29,0x49333b,0xa28879,0xf3ef7d,
      0xbe1250,0xff6c24,0xa8e72e,0x00b543,0x065ab5,0x754665,0xff6e59,0xff9d81]
# Four adjacent VBXE palette entries share a travelling highlight.
WATER_COLORS=(0x153447,0x1a4154,0x286075,0x1a4154)
RELAY_COLORS=(0x283743,0x24313b,0x384b55,0x485c68,0x202c37,0x1a4659,
              0x38424e,0x54788a,0x487275,0x637981,0x85a9a3)
RELAY_INKS={2:25,3:27,4:26,5:28,9:30,11:29,13:31,14:23}

def relay_surface(image):
    def ink(c,x,y):
        if c != 16:
            return RELAY_INKS.get(c,c)
        if y%16 in (0,1):
            return 22 if y%16==0 else 23
        if (x+8*((y//16)%2))%32==0:
            return 22
        return 24 if (x%32,y%16)==(3,3) else 21
    result=image.copy()
    result.putdata([ink(c,i%image.width,i//image.width) for i,c in enumerate(image.getdata())])
    return result

def water_rgb(phase):
    return [b for i in range(4) for b in WATER_COLORS[(phase+i)%4].to_bytes(3,'big')]
def palette(defs):
    screen=[int(defs['l9'][k]) for k in range(1,17)]
    ids=[0]+[v-112 if v>=128 else v for v in screen]+[0]*15+list(range(32))
    rgb=[v for i in ids for v in PICO[i].to_bytes(3,'big')]
    rgb[17*3:21*3]=water_rgb(0)
    rgb[21*3:32*3]=[b for c in RELAY_COLORS for b in c.to_bytes(3,"big")]
    return rgb
def terrain_tile(sheet,raw,defs,tile,column):
    if not tile: return Image.new('L',(8,8),16)
    x,y=(tile%16)*8,(tile//16)*8
    pixels=sheet.crop((x,y,x+8,y+8))
    lookup={int(k):int(v) for k,v in defs['la'].items()}
    phase=defs['oM'][3]
    lookup.update({int(k):int(v) for k,v in phase.items()})
    if raw[0x3000+tile]&128:
        water=defs['oB'][(column*3)%len(defs['oB'])+1]
        lookup.update({int(k):int(v) for k,v in water.items()})
    # pal(ll,2) supplies two inks for the fillp(0x659a) tile pass.
    data=[]
    for i,c in enumerate(pixels.getdata()):
        ink=lookup.get(c,c)
        if ink==7:
            bit=15-(i%4+(i//8%4)*4)
            ink=13 if 0x659a&(1<<bit) else 4
        if raw[0x3000+tile]&128 and c in (12,15) and (column+i//8)%2==0:
            ink=17+(column+i%8+i//8)%4
        data.append(ink or 16)
    pixels.putdata(data)
    return pixels
def label_image(path):
    im=Image.open(path).convert('RGB').crop((16,24,144,152))
    colors=[tuple(c.to_bytes(3,'big')) for c in PICO]
    cache={}
    out=Image.new('L',im.size)
    for c in set(im.getdata()):
        cache[c]=32+min(range(32),key=lambda i:sum((a-b)**2 for a,b in zip(c,colors[i])))
    out.putdata([cache[c] for c in im.getdata()])
    return out
GLYPHS=['75557','26227','71747','71717','55711','74717','74757','71111','75757','75717']
def glyph(rows,color):
    im=Image.new('L',(3,len(rows)))
    im.putdata([color if int(r,16)&bit else 0 for r in rows for bit in (4,2,1)])
    return im


def player_burst(defs):
    """Bake one repeatable instance of the cart's _(x,y,18) particle tree."""
    import math
    import random
    from PIL import ImageDraw
    rng=random.Random(28)
    clouds=[]
    sparks=[]
    def spawn(x,y,radius,depth,delay,life,style,vy=0):
        clouds.append((x,y,radius,delay,life,style,vy))
        if radius>6:
            for _ in range(6,int(radius)+1,4):
                speed=rng.random()*radius**.5
                angle=rng.random()*math.tau
                sparks.append((x,y,3*speed*math.sin(angle),2*speed*(math.cos(angle)-.5),delay))
        area=0
        while area<radius*radius*.75:
            t,angle=rng.random(),rng.random()*math.tau
            r=2+radius*t**.5*depth/3
            area+=r*r
            dx,dy=radius*(1-t)*math.sin(angle),radius*(1-t)*math.cos(angle)
            if depth==1 or (depth==1.5 and radius>8):
                spawn(x+dx,y+dy-r,r,depth+.5,delay+life*.45+12*(1-t),
                      4+r*.75,'lw',-rng.random()*.5)
            else:
                clouds.insert(0,(x+dx,y+dy-1,r*1.25,delay+life/6+12*(1-t),
                                 rng.random()*8+r*3,'lv',-.5))
    spawn(0,0,18,1,0,10,'lb')
    def circle(im,cx,cy,r,ink,pattern,outline=False):
        pattern=str(pattern or '0')
        mask=int(pattern.split('.')[0],0)
        transparent='.' in pattern
        for y in range(max(0,cy-r),min(im.height,cy+r+1)):
            for x in range(max(0,cx-r),min(im.width,cx+r+1)):
                d=(x-cx)**2+(y-cy)**2
                if d>r*r or (outline and d<(r-1)**2):continue
                secondary=mask & (1<<(15-(x%4+4*(y%4))))
                if secondary and transparent:continue
                im.putpixel((x,y),32+((ink>>4) if secondary else (ink&15)))
    # Trim symmetrically so the renderer always centres on the collision.
    for tick in range(1,48,2):
        im=Image.new('L',(89,89))
        for x,y,r,start,life,style,vy in clouds:
            age=tick-start
            if not 0<age<=life:continue
            obj=defs[style]
            seq=obj['oG']
            phase=seq[max(1,math.ceil(len(seq)*age/life))]
            ink=int(phase[1],0)
            rr=max(1,round(r*(1-float(obj['l_'])*math.sin(math.pi*age/life))))
            cx=44+round(x)
            cy=44+round(y+vy*(1-.97**age)/.03)
            circle(im,cx,cy,rr,ink,phase.get(2),True)
            circle(im,cx,cy-1,max(0,rr-1),ink,phase.get(3))
            circle(im,cx,cy-1-round(rr*.1),max(0,round(rr*.9)-1),ink,phase.get(4))
        pen=ImageDraw.Draw(im)
        for x,y,vx,vy,start in sparks:
            age=tick-start
            if 0<age<11:
                travel=(1-.75**age)/.25
                sx,sy=44+x+vx*travel,44+y+vy*travel
                pen.line((sx,sy,sx+2*vx*.75**age,sy+2*vy*.75**age),fill=39)
        bounds=im.getbbox()
        if not bounds:break
        half_x=max(44-bounds[0],bounds[2]-45)
        half_y=max(44-bounds[1],bounds[3]-45)
        yield im.crop((44-half_x,44-half_y,45+half_x,45+half_y))
