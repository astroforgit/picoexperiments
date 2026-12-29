#!/usr/bin/env python3
"""Check the pictures of the station edition: python3 art/check_station.py. Writes art/station/preview.png."""
import sys
from pathlib import Path
from PIL import Image
from check_art import INK,MONSTERS,TITLE,load
ART=Path(__file__).resolve().parent/'station'
sys.path.insert(0,str(ART.parents[1]/'station'))
FIELDS=[(3,10,((28,32),(40,80),(84,120),(128,152))),(15,22,((28,32),(40,80),(84,116),(124,132),(136,152)))]
def main():
 jobs=[(f'monsters/m{k:02}.png',(w*n,h)) for k,(w,h,n) in MONSTERS.items()]
 jobs+=[(f'walls/s{k}.png',(48,12)) for k in range(1,9)]+[(f'floors/s{k}.png',(32,32)) for k in range(1,9)]
 jobs+=[(f'floors/{p.name}',(32,32)) for p in sorted((ART/'floors').glob('option-*.png'))]
 jobs+=[('title/title.png',TITLE),('panel/panel.png',(160,26))]
 failed=False
 for name,size in jobs:
  if not (ART/name).exists():print(name,'missing');failed=True;continue
  im,bad=load(ART/name,size);px=list(im.convert('RGB').getdata()) if not bad else []
  if px:
   w=im.width;solid=im.getchannel('A').getextrema()[0]==255
   if not name.startswith('monsters') and not solid:bad.append('must be opaque')
   if name.startswith('floors'):
    if px.count(INK[1])<.8*len(px):bad.append(f'only {100*px.count(INK[1])//len(px)}% teal')
    if set(px)-{INK[0],INK[1]}:bad.append('only teal and black')
   if name.startswith('walls') and any(p==INK[2] for i,p in enumerate(px) if i%w<36):bad.append('amber outside tile 4')
   if name.startswith('monsters'):
    body=[p for p,a in zip(px,im.getchannel('A').getdata()) if a]
    if body.count(INK[1])>body.count(INK[2])+body.count(INK[3]):bad.append('mostly teal, vanishes on the floor')
   if name.startswith('panel') and any(px[y*w+x]!=INK[0] for a,b,spans in FIELDS for y in range(a,b) for l,r in spans for x in range(l,r)):bad.append('the boxes must be black')
  failed|=bool(bad)
  if bad:print(name,*bad,sep=', ')
 print('problems found' if failed else f'ok, {len(jobs)} pictures')
 if not failed:floors()
 sys.exit(failed)
def floors():
 """Every floor in the same little room: the eight sectors, then the options."""
 import numpy as np,look
 screen=np.array([[0,0,0],[0,24,70],[118,166,8],[92,190,240]],np.uint8)
 free=np.zeros((24,40),bool);free[3:21,3:37]=True;free[9:15,12:16]=False;free[9:15,25:28]=False
 names=[f's{k}' for k in range(1,9)]+[p.stem for p in sorted((ART/'floors').glob('option-*.png'))]
 sheet=Image.new('RGB',(4*330,(len(names)+3)//4*200))
 for i,n in enumerate(names):
  tile=look.inks(Image.open(ART/'floors'/f'{n}.png'))
  a=look.room(free,i,i+1 if i<8 else 1,[(150,100)],tile=tile)
  sheet.paste(Image.fromarray(screen[a]).resize((320,192),0),(i%4*330,i//4*200))
 sheet.save(ART/'preview.png')
if __name__=='__main__':main()
