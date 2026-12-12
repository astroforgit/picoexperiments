"""Intro-only bitmaps drawn at the larger cinematic scale. No gameplay data."""
import math
from PIL import Image,ImageDraw

def fighter(k):
    im=Image.new('1',(104,52))
    d=ImageDraw.Draw(im)
    def poly(pts,c=1):d.polygon(pts,fill=c)
    def ln(pts,c=1):d.line(pts,fill=c)
    # Mirrored swept wings and twin turbine pods
    for side in (0,1):
        def p(*xy):
            return [(x,y if not side else 51-y) for x,y in zip(xy[::2],xy[1::2])]
        poly(p(16,2,31,3,68,21,32,24,28,12))
        poly(p(19,3,29,4,58,18,35,17,29,10),0)
        ln(p(25,4,44,15,34,13,26,6))
        poly(p(18,1,33,1,39,3,16,3))
        ln(p(32,6,29,9),0)
        for j in range(4):ln(p(39+j*4,11+j*2,36+j*4,15+j*2),0)
        poly(p(18,12,39,12,59,19,58,23,20,23,14,20,14,15),0)
        poly(p(17,14,36,13,56,19,56,21,18,21))
        poly(p(16,15,34,15,42,19,17,20),0)
        ln(p(22,16,34,16))
        ln(p(25,18,36,18))
        for j in range(3):ln(p(39+j*3,15+j,37+j*3,19+j),0)
        for j in (14,16,19,21):ln(p(j,14,j,20),int(j!=19))
        for off in (-1,0,1):
            n=(5*k+off*3+side*7)%11
            ln(p(2+n,17+off,12,17+off))
        ln(p(10,15,12,15))
        ln(p(10,19,12,19))
        poly(p(24,22,32,20,56,20,72,17,84,21,99,24,102,26,30,26),0)
    poly([(22,25),(39,22),(55,21),(62,17),(72,17),(83,21),(102,25),(99,27),(75,30),(51,31),(37,29)])
    poly([(28,25),(46,23),(54,23),(51,25),(45,27)],0)
    poly([(52,25),(62,18),(72,18),(80,22),(69,21),(64,22),(61,25)],0)
    ln([(61,21),(66,19),(71,19)])
    poly([(57,28),(68,23),(81,23),(94,25),(72,25),(66,28)],0)
    ln([(73,26),(99,26)],0)
    ln([(36,28),(54,28)],0)
    for x in range(42,54,3):ln([(x,26),(x-2,28)],0)
    for x in range(70,87,3):d.point((x,28),0)
    d.point((65+k,20),1)
    return im

def kraken(k):
    im=Image.new('1',(104,96))
    d=ImageDraw.Draw(im)
    def poly(p,c=1):d.polygon(p,fill=c)
    def ln(p,c=1,w=1):d.line(p,fill=c,width=w)
    phase=k*math.pi/2
    # Segmented arms taper along cubic curves. The tips lag behind the roots.
    arms=[((45,42),(57,-6),(83,43),(91,9)),
          ((52,43),(74,4),(89,38),(101,28)),
          ((53,47),(71,25),(94,64),(100,43)),
          ((46,50),(77,24),(103,87),(78,69)),
          ((36,51),(81,47),(59,101),(93,78)),
          ((28,51),(70,75),(31,94),(70,88)),
          ((22,52),(55,80),(2,92),(21,68))]
    for j,ctrl in enumerate(arms):
        pts=[]
        for i in range(41):
            u=i/40
            coeff=[(1-u)**3,3*u*(1-u)**2,3*u*u*(1-u),u**3]
            x,y=[sum(a*q[b] for a,q in zip(coeff,ctrl)) for b in (0,1)]
            y+=u*(5*math.sin(phase+j*1.6-u*5))
            x+=u*2*math.cos(phase+j)
            pts.append((round(x),round(y)))
        for layer in (0,1,2):
            for i,(x,y) in enumerate(pts):
                r=max(0,6-i//6)
                if layer==0:r+=2
                if layer==2:r-=2
                if r<0:continue
                d.ellipse((x-r,y-r,x+r,y+r),fill=int(layer==1))
        for i,(x,y) in enumerate(pts[4:29:3]):
            d.point((x,y),1)
            if i%2==0:d.point((x+1,y),1)
    # Armoured crown, swept spines and a layered orbital socket.
    poly([(5,56),(8,36),(17,24),(34,14),(53,13),(72,22),(65,38),(53,53),(30,61),(19,55)],0)
    poly([(8,43),(10,32),(20,21),(32,15),(49,12),(69,15),(60,20),(76,22),(61,28),(68,31),(50,41),(46,49),(38,54),(26,51),(12,44)])
    poly([(12,34),(24,22),(37,17),(54,15),(61,16),(50,19),(34,21),(23,26)],0)
    poly([(22,30),(36,22),(60,20),(52,24),(36,25)],0)
    poly([(29,33),(42,26),(65,23),(51,29),(43,30),(32,39)],0)
    poly([(37,40),(48,31),(61,30),(46,38),(40,49),(33,49)],0)
    for i in range(4):ln([(35+4*i,15),(33+4*i,19)],0)
    for i in range(7):d.point((20+i*3,26-i),1)
    # Brow, eye slit and hooked jaw with interleaved teeth.
    poly([(6,42),(12,34),(32,29),(24,42),(17,46),(12,53),(5,57),(7,49),(13,42)],0)
    poly([(4,42),(15,32),(33,28),(24,34),(12,38)])
    poly([(12,41),(25,35),(19,42),(14,43)])
    if k==2:ln([(12,41),(24,36)],0,2)
    ln([(17,39),(17,42)],0)
    poly([(3,56),(6,45),(12,40),(10,46),(23,44),(33,38),(30,45),(18,48),(9,48)])
    for i in range(5):
        x=10+i*4
        poly([(x,47-i//2),(x+3,46-i//2),(x+1,51-i//2+(i%2))])
    jaw=[0,2,4,2][k]
    poly([(7,54+jaw),(18,55+jaw),(29,48),(37,47),(32,54),(22,61+jaw),(13,60+jaw)])
    ln([(13,57+jaw),(20,57+jaw),(30,51)],0)
    for i in range(4):
        x=11+4*i;y=55+jaw-i
        poly([(x,y),(x+1,y-3),(x+3,y)])
    return im
