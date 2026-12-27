#!/usr/bin/env python3
"""Check the delivered pictures: python3 art/check_art.py. Writes art/preview.png."""
import sys
from pathlib import Path
from PIL import Image
ART=Path(__file__).resolve().parent
sys.path.insert(0,str(ART.parent/'xe'))
from assets import encode
INK=[(0,0,0),(10,136,135),(255,110,5),(255,248,235)]   # black, teal, amber, ivory
# number: width, height, frames
MONSTERS={3:(12,42,1),5:(14,14,1),8:(7,7,2),9:(18,13,1),10:(20,20,1),11:(14,14,1),12:(16,16,1),13:(7,7,2),
 14:(7,7,2),16:(9,9,2),18:(9,9,2),19:(8,6,1),20:(9,9,2),21:(8,8,2),22:(8,8,2),24:(16,16,1),25:(22,22,1),
 26:(16,16,1),27:(11,11,1),28:(15,15,1),29:(27,27,1),30:(11,11,1),35:(77,35,1),36:(83,38,1),37:(6,6,1),
 38:(7,7,2),39:(9,9,1),41:(5,5,2),42:(96,44,1),45:(6,7,1),47:(37,67,1),50:(43,44,1),52:(7,7,1),54:(4,4,2)}
TITLE=(160,136);TITLE_LIMIT=2600
def load(path,size):
 im=Image.open(path).convert('RGBA');bad=[]
 if im.size!=size:return im,[f'size {im.size}, wanted {size}']
 px=list(im.getdata())
 if {p[3] for p in px}-{0,255}:bad.append('alpha must be 0 or 255')
 other={p[:3] for p in px if p[3] and p[:3] not in INK}
 if other:bad.append(f'{len(other)} colours outside the four, e.g. {sorted(other)[:3]}')
 return im,bad
def main():
 failed=False;shown=[]
 for k,(w,h,n) in MONSTERS.items():
  p=ART/'monsters'/f'm{k:02}.png'
  if not p.exists():print(f'm{k:02} missing');continue
  im,bad=load(p,(w*n,h))
  if not bad:
   if im.getchannel('A').getextrema()[1]==0:bad.append('empty')
   if n==2 and im.crop((0,0,w,h)).tobytes()==im.crop((w,0,2*w,h)).tobytes():bad.append('both frames are equal')
  failed|=bool(bad);print(f'm{k:02}',*(bad or ['ok']),sep=', ');shown.append((k,im))
 p=ART/'title'/'title.png'
 if p.exists():
  im,bad=load(p,TITLE)
  if not bad:
   if im.getchannel('A').getextrema()[0]<255:bad.append('the title must be opaque')
   v=[INK.index(q) for q in im.convert('RGB').getdata()]
   n=len(encode(bytes(v[i]<<6|v[i+1]<<4|v[i+2]<<2|v[i+3] for i in range(0,len(v),4))))
   print('title packed',n,'of',TITLE_LIMIT)
   if n>TITLE_LIMIT:bad.append('too detailed for the 130XE: fewer dots, more flat areas')
  failed|=bool(bad);print('title',*(bad or ['ok']),sep=', ')
 else:print('title missing')
 for name in ('pig','butcher','sausage','other'):
  for path,size in ((ART/'hero'/f'{name}.png',(64,16)),(ART/'hero'/f'{name}-portrait.png',(48,48))):
   if not path.exists():
    if name!='other':print(path.stem,'missing')
    continue
   im,bad=load(path,size)
   if not bad and size==(64,16):
    cells=[im.crop((x*8,y*8,x*8+8,y*8+8)).tobytes() for y in (0,1) for x in range(8)]
    if len(set(cells[:8]))<8 or any(a==b for a,b in zip(cells[:8],cells[8:])):bad.append('equal directions or steps')
   failed|=bool(bad);print(path.stem,*(bad or ['ok']),sep=', ')
 for k in range(1,9):
  path=ART/'walls'/f's{k}.png'
  if not path.exists():print(path.stem,'missing');continue
  im,bad=load(path,(48,12))
  if not bad:
   if im.getchannel('A').getextrema()[0]<255:bad.append('walls must be opaque')
   px=list(im.convert('RGB').getdata())
   if any(q==INK[2] for i,q in enumerate(px) if i%48<36):bad.append('amber outside tile 4')
   if px.count(INK[3])>58:bad.append('too much ivory')
  failed|=bool(bad);print(path.stem,*(bad or ['ok']),sep=', ')
 if shown:
  # Real size on top, four times as large below.
  sheet=Image.new('RGB',(900,1500),(0,0,0));x=y=row=0
  for k,im in shown:
   big=im.resize((im.width*4,im.height*4),0)
   if x+big.width+im.width+16>900:x=0;y+=row+10;row=0
   sheet.paste(im.convert('RGB'),(x,y),im);sheet.paste(big.convert('RGB'),(x+im.width+4,y),big)
   x+=big.width+im.width+16;row=max(row,big.height)
  sheet.crop((0,0,900,min(1500,y+row+4))).save(ART/'preview.png')
 sys.exit(failed)
if __name__=='__main__':main()
