from pathlib import Path
from PIL import Image,ImageDraw,ImageOps
import math
A=Path(__file__).resolve().parents[1]
K,T,G,W=[(0,0,0),(10,136,135),(255,110,5),(255,248,235)]
def save(im,path):
 p=A/(path+'.png');p.parent.mkdir(exist_ok=True);im.save(p)
def screen(im):
 colors={K:K,T:(16,53,97),G:(125,228,64),W:(102,189,228)}
 out=im.convert('RGB');out.putdata([colors[q] for q in out.getdata()]);return out
# Pack the four-colour title source and draw the Polish logo at native resolution.
pal=Image.new('P',(1,1));pal.putpalette([v for col in [K,T,G,W]*64 for v in col])
raw=Image.open(A/'source/grinder.png').convert('RGB')
pic=raw.resize((129,83),Image.Resampling.LANCZOS).quantize(palette=pal,dither=0).convert('RGB')
out=Image.new('RGB',(160,136),K);out.paste(pic,(15,53))
d=ImageDraw.Draw(out)
glyphs={
'M':[17,27,21,21,17,17,17],'A':[14,17,17,31,17,17,17],'S':[15,16,16,14,1,1,30],
'Z':[31,1,2,4,8,16,31],'Y':[17,17,10,4,4,4,4],'N':[17,25,25,21,19,19,17],
'K':[17,18,20,24,20,18,17],'D':[30,17,17,17,17,17,30],'O':[14,17,17,17,17,17,14],
'I':[14,4,4,4,4,4,14],'Ę':[31,16,16,30,16,16,31]}
for txt,y,sy in [('MASZYNKA',2,4),('DO MIĘSA',32,3)]:
 pts=set()
 for j,c in enumerate(txt):
  if c==' ':continue
  for i,row in enumerate(glyphs[c]):
   for k in range(5):
    if row&(16>>k):
     for a in range(4):
      for b in range(sy):pts.add((9+j*18+k*3+a+(6-i)//3,y+sy*i+b))
 for x,v in pts:d.rectangle((x+1,v+1,x+1,v+2),T)
 for x,v in pts:
  c=W if v-y<sy*3 or v-y>=sy*6 else T
  if (x,v-1) not in pts:c=W
  if (x,v+1) not in pts:c=G
  d.point((x,v),c)
d.line((111,52,109,55,109,57,112,57),G,width=2)
for x,y in [(6,76),(22,112),(150,96),(130,125)]:
 d.line((x,y-2,x,y+2),T);d.line((x-1,y,x+1,y),W)
for x in range(47,60,4):d.line((x,39,x-2,46),G,width=2)
save(out,'title/title')
out.resize((800,340),0).save(A/'poster.png')

