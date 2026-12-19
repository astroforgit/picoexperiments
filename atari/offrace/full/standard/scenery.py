"""Compile the three RGB sheets directly to ANTIC E and D two-bit data."""
from pathlib import Path
import numpy as np
from PIL import Image

def sheet(name):
    return np.asarray(Image.open('art/'+name+'.png').convert('RGB'),dtype=np.int16)

def encode(rgb,h,palette,width=160,weights=(1,1,1,1)):
    # Vote by ink coverage within each hardware pixel. Never mix shades
    # or dither them, and give fine outlines priority on small props.
    ny,nx=rgb.shape[:2]
    distances=[np.abs(rgb-c).sum(axis=2) for c in palette]
    ink=np.argmin(distances,axis=0)
    cell=(np.arange(ny)[:,None]*h//ny)*width+np.arange(nx)*width//nx
    votes=np.bincount((cell*4+ink).ravel(),minlength=h*width*4).reshape(h,width,4)
    indices=np.zeros((h,160),dtype='u1')
    start=(160-width)//2
    indices[:,start:start+width]=(votes*weights).argmax(axis=2)
    return bytes(indices[:,0::4]*64+indices[:,1::4]*16+indices[:,2::4]*4+indices[:,3::4])

def compile_art(out):
    land,menu,trucks=map(sheet,['land','menu','trucks'])
    inks=[(0,0,0),(0,245,245),(255,255,255),(255,32,52)]
    cards=[]
    for y,end,width in [(0,372,100),(376,694,124),(708,971,136),(985,1254,120)]:
        cards.append(encode(menu[y:end],25,inks,width,(1.08,1,1.08,1)))
    for i,(y,end) in enumerate([(0,221),(222,443),(444,664),(666,887)]):
        terrain=(36,110,190) if i==3 else (245,95,24)
        sky=(16,18,46),(95,215,250),terrain,(255,250,222)
        scene=land[y:end]
        (out/f'sky{i}').write_bytes(encode(scene,36,sky,weights=(1.15,1,1,1.1)))
        cards.append(encode(scene,25,[sky[k] for k in (0,1,3,2)],weights=(1.15,1,1,1.1)))
    for y,end,width in [(21,269,56),(310,576,76),(594,965,52),(998,1240,64)]:
        cards.append(encode(trucks[y:end,275:975],25,inks,width,(1,1.7,1.15,1)))
    assert len(cards)==12 and all(len(card)==1000 for card in cards)
    (out/'cards').write_bytes(b''.join(card+bytes(24) for card in cards))

if __name__=='__main__':
    compile_art(Path('build'))
