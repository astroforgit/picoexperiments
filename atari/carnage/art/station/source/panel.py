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
im=Image.new('RGB',(160,26),K)
d=ImageDraw.Draw(im);r=d.rectangle;l=d.line;p=d.point
def bevel(x,y,w,h):
 r((x,y,x+w-1,y+h-1),G)
 l((x,y+h-2,x,y,x+w-2,y),W)
 l((x+w-1,y+1,x+w-1,y+h-1,x+1,y+h-1),K)
 r((x+1,y+1,x+w-3,y+h-3),K)
bevel(0,0,21,26)
for y in [0,12]:
 bevel(21,y,14,13);bevel(34,y,49,13)
 bevel(82,y,41 if y==0 else 37,13)
 bevel(122 if y==0 else 118,y,34 if y==0 else 38,13)
 for x in [22,33,81,120 if y==0 else 117,154]:
  for v in [y+2,y+9]:p((x,v),W)
 for x in range(156,160):
  l((x,y+1,x,y+10),G)
 for v in [2,5,8]:l((156,y+v+1,158,y+v),K)
 p((157,y+1),W)
l((21,25,159,25),G)
for x in range(23,155,8):l((x,25,x+3,25),W)
for x,y in [(124,3),(120,15),(133,15)]:
 for j in [0,3,6]:l((x,y+j,x+1,y+j-1),G)
# Helmet, visor and jaw in the two raster bands
head=[
'......ggggg......',
'....ggwwtttgg....',
'...gwttttttttg...',
'..gwtttttttgttg..',
'..gttttgtttggtg..',
'.ggttttggggtttgg.',
'.gtggggwwwwggggg.',
'.gwwwwwwwwwwwwwg.',
'.gg...........gg.',
'.gt.gggg.gggg.tg.',
'.gt.wtt...ttw.tg.',
'.gg.ww..t..ww.gg.',
'..g.tt.gtt.tt.g..',
'..gttt.gtt.tttg..',
'...gtg..gg.gtgg..',
'...gtttttttttg...',
'....gtt....ttg...',
'...gggtgwwgtgg...',
'..gttgttttttgtg..',
'.gwttggttttggttg.',
'gwtttgggggggttttg',
'gtttgg.....ggtttg']
def stamp(x,y,rows):
 for j,row in enumerate(rows):
  for i,q in enumerate(row):
   if q!='.':p((x+i,j+y),dict(g=G,t=T,w=W)[q])
stamp(1,2,head)
stamp(24,3,['.tt.','tttt','w..w','gwwg','.tt.','tggt','t..t'])
stamp(24,15,['...w','..g.','.gg.','twwt','twtt','tttt','.tt.'])
stamp(36,3,['....','t..t','tttt','tttt','tttt','.tt.','....'])
stamp(36,15,['t..t','.tt.','tttt','wttw','.tt.','t..t','....'])
zones=[(3,[(28,31),(40,79),(84,119),(128,151)]),(15,[(28,31),(40,79),(84,115),(124,131),(136,151)])]
for y,z in zones:
 for a,b in z:assert not im.crop((a,y,b+1,y+7)).getbbox(),(y,a,b)
save(im,'panel/panel')
for y in range(26):
 for x in range(160):
  im.putpixel((x,y),{K:K,G:(130,63,18),W:(255,208,99),T:(139,224,45) if y<12 else (255,126,37)}[im.getpixel((x,y))])
im.resize((960,78),0).save(A/'console.png')

