"""Intro actor cels from the one-bit master buffers."""
from PIL import Image,ImageDraw
from pathlib import Path
art=Path(__file__).parent/'art'

def fighter(k):
    im=Image.frombytes('1',(104,52),(art/'jet.1bpp').read_bytes())
    d=ImageDraw.Draw(im)
    for n,y in enumerate((20,33)):
        d.rectangle((0,y-3,10,y+3),fill=0)
        reach=(0,4,2,5)[(k+2*n)%4]
        d.polygon([(reach,y),(10,y-2),(10,y+2)],1)
        d.line((6,y,9,y),0)
        for i in (-2,0,2):d.line((14,y+i,16,y+i),1)
        for i in range(19,25):
            d.point((i,y+1+i%2),0)
        d.line((26,y-3,26,y+1),0)
    # A glint crossing the black canopy, and position lights.
    u=59+k*2
    d.line((u,21,u+3,23),1)
    if k==1:
        for y in (5,47):d.line((14,y,19,y),1)
    return im

def kraken(k):
    im=Image.frombytes('1',(104,96),(art/'void.1bpp').read_bytes())
    d=ImageDraw.Draw(im)
    # The slit tracks the ship. Lower the brow as the alien fires.
    d.rectangle((21,25,29,32),fill=0)
    y=(24,25,27,25)[k]
    d.ellipse((21,y,29,32),fill=1)
    x=(25,24,23,24)[k]
    d.line((x,y,x,32),0)
    d.point((x-1,29),0)
    d.point((x+1,28),0)
    for i in range(4):
        d.line((29+i*3,11-i,30+i*3,12-i),0)
    # Separate curved distal arms with staggered beats and tapering tips.
    d.rectangle((0,84,103,95),fill=0)
    for j,(sx,sy) in enumerate(((45,83),(61,83),(85,83))):
        beat=(0,1,0,-1)[(k+j)%4]
        centers=[]
        for i in range(12-j):
            bend=round(i*(.65 if j==0 else .13)-(.14-.055*beat)*max(i-3,0)**2 + beat*i*.32)
            centers.append((sx+bend,sy+i))
        for i,(px,py) in enumerate(centers):
            r=max(0,(8-i)//3)
            d.line((px-r,py,px+r,py),1)
    return im
