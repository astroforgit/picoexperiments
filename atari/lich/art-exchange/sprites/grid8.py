from PIL import Image
from pathlib import Path
base=Path(__file__).resolve().parent
ref=base.parent/'reference'
pal=list(Image.open(ref/'palette16.png').convert('RGB').getdata())
def sprite(rows):
 rows=rows.split();assert len(rows)==8 and max(map(len,rows))<=8,rows
 im=Image.new('RGBA',(8,8))
 for y,r in enumerate(rows):
  for x,c in enumerate(r):
   if c!='.':im.putpixel((x,y),pal[int(c,16)]+(255,))
 return im
def strip(frames):
 out=Image.new('RGBA',(8*len(frames),8))
 for i,f in enumerate(frames):out.paste(sprite(f),(i*8,0))
 return out
