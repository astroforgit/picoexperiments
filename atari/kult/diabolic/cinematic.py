"""Into the Dark | optional 320x160 cinematic. All coordinates in Atari pixels."""
import random, struct, subprocess, os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from math import sin, cos, pi
ROOT=Path(__file__).resolve().parent
W,H=320,160
N=202
def ease(t):
    t=max(0,min(1,t))
    return t*t*(3-2*t)

from cinematic_ink import fighter,kraken
ship=[fighter(i) for i in range(4)]
alien=[kraken(i) for i in range(4)]
title=Image.frombytes('1',(256,192),(ROOT/'title-art.bin').read_bytes()).crop((0,5,196,82))
# Isolate the lettering from the fighter on the menu illustration.
td=ImageDraw.Draw(title)
td.polygon([(156,76),(157,69),(176,65),(196,56),(196,77)],fill=0)
td.rectangle((110,0,119,0),fill=0)
rnd=random.Random(666)
stars=[(rnd.randrange(320),rnd.randrange(160),rnd.choice([0,0,0,1,1,2,3]),rnd.randrange(60)) for _ in range(218)]
def spiral(n,radius,tilt):
    pts=[]
    for i in range(n):
        r=rnd.random()**1.35
        angle=pi*(i%2)+r*5+rnd.gauss(0,.15+.42*(1-r))
        x=radius*r*cos(angle)
        y=radius*(.37*r*sin(angle)+rnd.gauss(0,.048))
        pts.append((round(x*cos(tilt)-y*sin(tilt)),round(y*cos(tilt)+x*sin(tilt))))
    return pts
galaxies=[(spiral(1150,62,-.42),118,30),(spiral(615,42,.35),310,137),(spiral(300,26,-.5),425,27)]
debris=[(rnd.uniform(0,2*pi),rnd.uniform(1,6),rnd.randrange(8,28)) for _ in range(128)]
warp=[(rnd.uniform(0,2*pi),rnd.random()) for _ in range(135)]
def sparkle(d,x,y,r):
    d.line((x-r,y,x+r,y),1)
    d.line((x,y-r,x,y+r),1)
    if r>=4:d.rectangle((x-1,y-1,x+1,y+1),fill=1)
def blit(im,art,x,y,w):
    h=round(w*art.height/art.width)
    if h<1:return
    a=art.resize((w,h),Image.Resampling.NEAREST)
    pos=(round(x-w/2),round(y-h/2))
    im.paste(a,pos,a.filter(ImageFilter.MaxFilter(3)))

def flight(im,t,x,y,w,pitch,boost=0):
    # Draw the twin jets in local space so that the plumes follow the turn.
    rng=random.Random(t)
    layer=Image.new('1',(208,56))
    d=ImageDraw.Draw(layer)
    for v in (22,35):
        length=16+rng.randrange(12)+round(64*boost)
        d.polygon([(114,v-2),(114-length,v),(114,v+2)],1)
        d.line((108-length,v,111-length,v),1)
    layer.paste(ship[t%4],(104,2),ship[t%4])
    a=layer.resize((w*2,max(1,round(w*56/104))),0)
    # Pad equally around the center of the fuselage before pitching.
    pad=Image.new('1',(w*3,w*2))
    pad.paste(a,(0,w-a.height//2))
    a=pad.rotate(pitch,resample=0)
    box=a.getbbox()
    if box:
        pos=(round(x+box[0]-1.5*w),round(y+box[1]-w))
        art=a.crop(box)
        im.paste(art,pos,art.filter(ImageFilter.MaxFilter(3)))

def horizon(d,t):
    # Parallax grazing light along the limb of a planet.
    cx=75-2*t
    cy=334+t
    for radius in (236,232,231):
        d.ellipse((cx-radius,cy-radius,cx+radius,cy+radius),fill=0,outline=1)
    rng=random.Random(67)
    for _ in range(420):
        a=rng.uniform(-.93,.93)
        r=229-55*rng.random()**2
        x=cx+sin(a)*r;y=cy-cos(a)*r
        size=rng.randrange(1,9)
        d.line((x,y,x+size,y+size*sin(a)),1)
    px=cx+107
    py=cy-211
    sparkle(d,px,py,8)
    d.line((px-25,py,px+25,py),1)

def frame(t):
    im=Image.new('1',(W,H))
    d=ImageDraw.Draw(im)
    rng=random.Random(t)
    warp_in=ease((t-118)/20)
    speed=warp_in*(1-ease((t-142)/16))
    travel=min(t,155)+min(28,max(t-115,0))**2*.35+ease(t/32)*78
    shake={88:2,89:-1,97:-4,98:6,99:-4,100:3,101:-2,102:1}.get(t,0)
    for pts,x,y in galaxies:
        gx=round((x-travel*.57+70)%480-70)
        d.point([(gx+u,y+v) for i,(u,v) in enumerate(pts) if i%10>=speed*10],1)
    for x,y,z,p in stars:
        x=round((x-travel*(.08,.38,1.2,2.7)[z])%320)
        if z==3 and (p+t)%60<9:
            sparkle(d,x,y,1+int(3*sin(pi*((p+t)%60)/9)))
        else:
            trail=int(z*(speed*6+3*ease((t-10)/18)*(t<32)))
            d.line((x,y,x+trail,y),1)

    if t<32:
        horizon(d,t)
        u=t/31
        flight(im,t,-26+431*u**1.65,98-61*u+13*sin(2*pi*u),
               round(22+207*ease((t-4)/21)),round(6+9*sin(pi*u)),ease(t/19))
        return im
    if t<50:
        # Cut on the flyby to a close-up. The eye closes to a slit.
        u=ease((t-32)/17)
        w=round(402-226*u)
        x=round(154+.26*w+7*u)
        y=round(66+.19*w-16*u)
        blit(im,alien[(0,1,2,1,0,0)[(t-32)//3]],x,y,w)
        if t>=43:
            px=round(x-.42*w);py=round(y+.01*w)
            r=(t-42)*2
            d.ellipse((px-r,py-r,px+r,py+r),fill=0,outline=1)
            sparkle(d,px,py,r+3)
        return im

    if 50<=t<97:
        ax=round(247-18*ease((t-65)/22))
        ay=round(73+7*sin((t-50)*.16))
        recoil=max(0,1-abs(t-88)/3)
        blit(im,alien[(t//3)%4],ax+round(recoil*9),ay,104)
        if recoil:sparkle(d,ax-43,ay,round(16*recoil))
        if t<=71:
            ox=204-(t-51)*12
            oy=73
            for r in (9+t%3,6):
                d.ellipse((ox-r,oy-r,ox+r,oy+r),fill=0,outline=1)
            sparkle(d,ox,oy,5)
            d.line((ox+12,oy,ox+32,oy),1)
            if t<54:sparkle(d,203,73,(54-t)*4)
    if 50<=t<122:
        duck=ease((t-54)/10)
        climb=ease((t-64)/15)
        x=round(69+13*duck-21*climb+25*ease((t-99)/18))
        y=round(71+53*duck-50*climb+5*sin((t-78)*.19)*climb)
        pitch=-23*sin(pi*max(0,min(1,(t-54)/10)))+19*sin(pi*max(0,min(1,(t-64)/15)))
        flight(im,t,x,y,round(104-23*duck+23*climb),pitch,.45*(duck-climb))
    for start in (80,89):
        age=t-start
        if 0<=age<=8:
            bx=107+age*11
            for side in (-1,1):
                by=round((76 if start==80 else 78)-age*.6)+side*(8-age//2)
                d.line((bx-14,by,bx,by),1,width=2)
                sparkle(d,bx,by,3)
            if age<2:sparkle(d,109,76,8)
    if 97<=t<129:
        k=t-97;cx,cy=229,79
        # The shell separates into tiles carrying the actual alien pixels.
        if k<18:
            for j in range(6):
                for i in range(8):
                    dx=i-3.5;dy=j-2.5
                    force=1+k*(.16+.04*((i*7+j*3)%5))
                    part=alien[0].crop((i*13,j*16,i*13+13,j*16+16))
                    part=part.rotate(k*(i-j)*3,expand=True)
                    blit(im,part,cx+dx*13*force,cy+dy*16*force+.09*k*k,max(2,part.width-k))
        for a,v,life in debris:
            if k>=life:continue
            r=(k+2)*v;size=(life-k)*.49
            px=cx+cos(a)*r;py=cy+sin(a)*r
            d.line((px,py,px+size*cos(a),py+size*sin(a)),1,width=1+int(k<7))
        if k<16:
            r=10+8*k
            d.ellipse((cx-r,cy-r,cx+r,cy+r),outline=1,width=2 if k<6 else 1)
            d.ellipse((cx-2*r,cy-r//3,cx+2*r,cy+r//3),outline=1)
            sparkle(d,cx,cy,62-k*4)
            r=max(0,round(33*sin(pi*min(1,(k+1)/10))))
            d.ellipse((cx-r,cy-r,cx+r,cy+r),fill=1)
            if k<6:d.line((0,cy,319,cy),1,width=2)
    if 122<=t<160:
        for a,b in warp:
            r=(((t-122)/16+b)%1)**2*225
            l=r*(1-.58*speed)
            d.line((160+cos(a)*l,80+sin(a)*l*.65,160+cos(a)*r,80+sin(a)*r*.65),1)
        if t<140:
            u=(t-122)/17
            flight(im,t,round(38+410*u**2),round(116-84*u),round(184+104*u),14,1)
    if 140<=t<152:
        r=round(73*sin(pi*(t-140)/12))
        sparkle(d,160,80,r)
        d.line((160-2*r,80,160+2*r,80),1,3)
    if t>=147:
        u=min(1,(t-147)/22)
        tw=round(196-178*(1-u)**3+23*sin(pi*u)**2)
        th=round(tw*title.height/title.width)
        d.rectangle((160-tw//2,80-th//2,160+tw//2,80+th//2),fill=0)
        blit(im,title,160,80,tw)
        for px,py,when in [(87,49,170),(247,77,180),(210,112,190)]:
            if abs(t-when)<6:sparkle(d,px,py,7-abs(t-when))
    if shake:
        shifted=Image.new('1',(W,H))
        shifted.paste(im,(shake,-shake//2))
        return shifted
    return im

def delta(old,new,base):
    # Literal runs addressed directly in the hidden framebuffer. Bridge small
    # gaps when three unchanged bytes cost no more than a new run header.
    result=bytearray()
    i=0
    while i<len(new):
        if new[i]==old[i]:
            i+=1
            continue
        start=i
        end=i+1
        while end-start<255 and end<len(new):
            if new[end]!=old[end]:i=end
            elif end-i>3:break
            end+=1
        result+=struct.pack('<BH',i-start+1,base+start)+new[start:i+1]
        i+=1
    assert result
    return bytes(result)+b'\0'

def create(frames,code):
    from intro_assets import buffer_bytes,segment,init,display_list,BUFFERS
    # Reuse the 160-line bitmap layout, omitting the story's text area.
    data=bytearray(b'\xff\xff'+segment(0x7000,code))
    for k,base in enumerate(BUFFERS):
        dl=0x7200+k*256
        data+=segment(dl,b'\x70'*2+display_list(base,dl)[:167]+b'\x41'+struct.pack('<H',dl))
    data+=init(0x7000)
    old=[bytes(6416)]*2
    batch=bytearray()
    def flush():
        return segment(0x7400,batch+b'\0')+init(0x7003)
    for i,im in enumerate(frames):
        b=i%2
        raw=buffer_bytes(im)
        encoded=delta(old[b],raw,BUFFERS[b])
        assert len(encoded)<0x4700
        if len(batch)+len(encoded)>=0x4700:
            data+=flush()
            batch.clear()
        batch+=encoded
        old[b]=raw
    data+=flush()+init(0x7006)
    return bytes(data)

def build():
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        binary=Path(tmp)/'cinematic.bin'
        subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'cinematic.asm'),'-o:'+str(binary)],check=True)
        return create((frame(t) for t in range(N)),binary.read_bytes())+(ROOT/'kult-diabolic-nointro.xex').read_bytes()

if __name__=='__main__':
    import sys
    Path(sys.argv[1]).write_bytes(build())
