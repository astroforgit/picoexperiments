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
from PIL import ImageFilter
pal={'x':K,'g':G,'w':W,'t':T}
def edge(im):
 mask=im.getchannel('A').filter(ImageFilter.MaxFilter(3))
 if im.width<=8:
  for x in (0,im.width-1):
   for y in (0,im.height-1):
    if not im.getpixel((x,y))[3]:mask.putpixel((x,y),0)
 bg=Image.new('RGBA',im.size,K);bg.putalpha(mask);bg.alpha_composite(im);return bg
def make(n,rows,changes=None):
 rows=rows.split();w=len(rows[0]);h=len(rows)
 def draw(rs):
  f=Image.new('RGBA',(w,h))
  for j,row in enumerate(rs):
   assert len(row)==w,(n,row)
   for i,c in enumerate(row):
    if c in pal:f.putpixel((i,j),pal[c]+(255,))
  return edge(f)
 a=draw(rows)
 if changes:
  alt=rows.copy()
  for j,row in changes.items():alt[j]=row
  b=draw(alt);assert a.tobytes()!=b.tobytes()
  f=Image.new('RGBA',(w*2,h));f.paste(a);f.paste(b,(w,0));a=f
 save(a,'monsters/m%02d'%n)
make(20,'......... .g..g..g. ..ggggg.. .gggtggg. ..wxgxw.. .ggggggg. .g.gxg.g. ...g.g... .........',{1:'..g...g..',3:'g.ggtgg.g',5:'..ggggg..',6:'..ggxgg..',7:'.g..g..g.'})
make(21,'........ ..g..g.. .gggggg. .gtggtg. ..gwwg.. .ggxxgg. .g....g. ........',{1:'.g....g.',3:'g.gtgg.g',5:'..gggg..',6:'..g..g..'})
make(22,'........ ...gg... .gggggg. ..wggw.. .ggttgg. ..gggg.. ..g..g.. ........',{1:'..g..g..',2:'..gggg..',4:'g.ggtt.g',5:'.gggggg.',6:'.g....g.'})
make(13,'....... .w..gg. .gggg.. ..gtg.. ..gggg. .gg..w. .......',{1:'.gg..w.',2:'..gggg.',4:'.gggg..',5:'.w..gg.'})
make(14,'....... ..ggg.. .ggwgg. .gwxwg. .ggwgg. ..ggg.. .......',{1:'...g...',2:'.ggggg.',3:'.gwwwg.',4:'.ggggg.',5:'...g...'})
make(38,'....... .ggggg. .gwxwg. .g...g. .gwxwg. ..ggg.. .......',{2:'.ggggg.',3:'.gwwwg.',4:'..ggg..',5:'.g...g.'})
make(8,'....... .w...w. .wgggw. ..gwg.. ..ggg.. ...g... .......',{1:'...g...',2:'..ggg..',3:'.wgwgw.',4:'.wgggw.'})
def gallery():
 files=sorted((A/'monsters').glob('m*.png'))
 out=Image.new('RGB',(222,300),T)
 x=y=row=0
 for f in files:
  a=Image.open(f)
  if x+a.width>222:x=0;y+=row+4;row=0
  out.paste(a,(x,y),a);row=max(row,a.height);x+=a.width+5
 out=screen(out.crop((0,0,222,y+row+1)));out.resize((888,out.height*4),0).save(A/'swarm.png')
make(16,'......... .g.....g. .ggggggg. ..gwgwg.. ...ggg... ..gxgxg.. .g.ggg.g. ....g.... .........',{1:'...g.g...',2:'..ggggg..',4:'.g.ggg.g.',6:'...ggg...',7:'..g...g..'})
make(18,'......... .g..w..g. ..gxgxg.. ..ggggg.. .gtwwwtg. .gggxggg. ..gtgtg.. ..g...g.. .........',{1:'..g...g..',2:'..ggwgg..',3:'.gggxggg.',5:'..ggxgg..',7:'.g.....g.'})
make(19,'........ .g.gg.g. .ggwwgg. .gtggtg. .g....g. ........')
make(37,'...... .g.g.. ..ggg. .gwg.. ..g.g. ......')
make(39,'......... .gg...gg. ..ggggg.. .gwgxgwg. ..ggwgg.. .gtgxgtg. .g.ggg.g. ..g...g.. .........')
make(41,'..... .g.g. .gwg. ..g.. .....',{1:'..g..',3:'.g.g.'})
make(45,'...... ..gg.. .gwwg. .gggg. .g..g. .g..g. ......')
make(52,'....... ..g.g.. .ggggg. .gwxwg. .ggggg. .w...w. .......')
make(54,'.g.. .gg. .wg. ....',{0:'....',3:'..g.'})
def twin(n,w,s):
 a=s.split();h=len(a)+2
 rs=['.'*w]
 for row in a:
  assert len(row)==(w+1)//2-1,(n,row)
  rs.append('.'+row+row[:w//2-1][::-1]+'.')
 make(n,' '.join(rs+['.'*w]))
twin(5,14,'g....g .g..gg .ggggg ..gttg g.gwwg .ggggg .gxttg g.gggg g.ggxg .g.ggg .g..gw ....g.')
twin(9,18,'w......g wg....gg .gg..ggg .gggggtt ..ggtggw .g..gggg g..ggttg ..gg.ggg .g..g.gw ....g.g. .....g..')
twin(11,14,'..gw.. .ggg.g .gxtgg .ggggg g.gggw ggxttg .ggggg ..gwgg .gggxt .g..gg gg.... w.....')
twin(12,16,'g...... .gg...g ..gg.gg .gggggg .gtxggw ggxgggg .gggtgg .g.gxgt g.gg.gw g.gtggg ..gg.xx .gg.... .g..... .w.....')
twin(24,16,'..g..gw .gg..gg .gtgggg gggxttg g..gggg .gggwww .gtgggg .gggxtt ..ggggg .gg.wwg .g..ggx gg..... gw..... .g.....')
twin(26,16,'.w..... .gg..g. .gg.ggg ..ggggg g.ggtxt gggggwg .ggxggg ..gggtg .gg.ggx .g.ggww g..gggg g..g..g ..gg... ..w....')
twin(27,11,'...gg .gggg ggxtg .gggw ggggg g.gtg ..gwg .gg.. .w...')
twin(28,15,'...g... g..g..g gg.gggg .ggttgg .ggggxw .g.gggg ..ggwww .gggggg gg.gxtg g..gggg ...g.gx ..gg..g ..w....')
twin(30,11,'g...g .gggg .gtgw .gggg gg.gg .ggxw ..ggg .gg.g g....')
def start(w,h):
 global im,d,c,H
 c=(w-1)/2;H=h;im=Image.new('RGBA',(w,h));d=ImageDraw.Draw(im)
def final(n):save(edge(im),'monsters/m%02d'%n)
def pair(points,col,width=1,solid=False):
 for sign in (-1,1):
  ps=[(int(c+sign*(x+.5 if c%1 else x)),y) for x,y in points]
  if solid:d.polygon(ps,col)
  else:d.line(ps,col,width=width)
def ball(x,y,r,fill,outline=K):
 d.ellipse((int(x-r),y-r,int(x+r),y+r),fill,outline)
def gun(x,y,r=3):
 ball(x,y,r,G);ball(x,y,r-2,K);d.point((int(x),y),W)
def mask(y,r):
 center=int(c)
 d.ellipse((center-r,y-r,center+r,y+r),G,K)
 pair([(1,y-2),(r-1,y-4),(r-2,y),(2,y)],K,solid=True)
 pair([(2,y-2),(r-2,y-3)],W)
 pair([(0,y-r+1),(0,y-3)],T)
 d.rectangle((center-r+2,y+2,center+r-2,y+r-2),K)
 for i in range(-r+3,r-2,2):d.line((center+i,y+2,center+i,y+3+int(i%3==0)),W)
start(12,42)
for j in range(6):
 y=2+j*5
 pair([(1,y+4),(4,y+2),(4,y),(1,y+1),(0,y)],G,solid=True)
 pair([(1,y+3),(2,y+2)],T)
 pair([(3,y+1),(4,y-1)],W)
d.rectangle((5,1,6,30),G)
pair([(4,40),(3,34),(1,32)],G,2)
mask(33,4);final(3)
for n,w in [(10,20),(25,22),(29,27)]:
 start(w,w)
 for i in range(3):
  y=w//2-4+i*4
  pair([(4,y),(w//2-4,y-3),(w//2-2,y+(i-1)*3)],G,2)
  pair([(w//2-2,y+(i-1)*3),(w//2-2,y+(i-1)*5)],W)
 pair([(3,7),(w//3,2),(w//4,6),(3,10)],G,solid=True)
 if n==25:
  pair([(1,5),(2,1),(4,1),(4,7)],G,solid=True);pair([(3,2),(3,5)],K)
 if n==29:
  for i in range(4):pair([(i*2,9),(i*3,2+i%2*4),(i*2+2,10)],G,solid=True)
 mask(w//2-1,w//3)
 for s in (-1,1):gun(c+s*(w//2-5),w-6,4 if w>20 else 3)
 pair([(1,w-5),(2,w-2),(3,w-6)],W,solid=True)
 final(n)

def weak(n,w,h,dx):
 for s in (-1,1):
  x=w//2+s*dx;y=h//2+8
  gun(x,y,min(5,w//2-dx))
  d.point((x,y),W)
 final(n)
def tooth(y,r):
 for k in range(-r,r+1,4):
  x=int(c)+k
  d.polygon([(x-1,y),(x+1,y),(x,y+3+int(k%3==0))],W)
# Breach ram: ridged horns, jointed mandibles, side engines.
start(77,35)
for j in range(3):
 pair([(9,14+j*3),(20+j*4,11+j*2),(34,15+j*4),(36,24+j*3)],G,3)
 pair([(21+j*4,10+j*2),(31,14+j*4)],W)
pair([(8,9),(20,9),(28,5),(32,1),(29,10),(20,16),(9,17)],G,solid=True)
pair([(14,11),(22,10),(28,6)],T,2)
for i in range(3):pair([(16+4*i,9-i),(18+4*i,14-2*i)],K)
pair([(9,21),(21,19),(24,25),(19,33),(19,26),(8,27)],G,solid=True)
pair([(21,24),(19,31)],W,2)
mask(15,14)
pair([(0,2),(4,6),(0,10)],T,solid=True)
pair([(11,15),(14,18),(11,28),(6,32),(9,23)],G,solid=True)
pair([(13,20),(11,27),(7,31)],W)
tooth(18,8);weak(35,77,35,30)
# Ice walker on long serrated legs
start(37,67)
for j in range(2):
 pair([(3+j*3,26),(12+j*4,36+j*3),(7+j*6,49),(10+j*6,63),(14+j*3,65)],G,3)
 pair([(12+j*4,36+j*3),(7+j*6,49),(10+j*6,62)],W)
 for s in [-1,1]:gun(c+s*(7+j*6),49,3)
for j in range(5):
 y=25+j*3
 pair([(0,y),(8-j,y-1),(4,y+2),(0,y+3)],G,solid=True)
 pair([(1,y+1),(5-j//2,y)],T)
pair([(7,20),(16,13),(14,5),(10,1),(12,11),(4,14)],G,solid=True)
pair([(13,6),(13,13),(8,17)],W)
pair([(6,23),(15,24),(17,35),(16,41)],G,3)
pair([(10,25),(16,31),(15,36)],T)
mask(17,10);gun(c,33,4);weak(47,37,67,16)
# Razor moth
start(83,38)
for j in range(3):
 y=1+j*9
 pair([(5,13+j*3),(19,y+3),(39-j*3,y),(35-j*3,y+7),(21,y+12),(6,25)],G,solid=True)
 pair([(9,15+j*3),(23,y+5),(37-j*3,y+2)],K)
 pair([(13,10+j*4),(28,y+1),(39-j*3,y)],W)
 for k in range(4):pair([(19+k*4,y+5),(15+k*4,y+10)],T)
pair([(3,11),(6,5),(13,2)],G,2)
for j in range(4):
 y=22+j*3;pair([(0,y),(7-j,y-2),(2,y+4),(0,y+4)],G,solid=True);pair([(0,y),(5-j,y-1)],K)
mask(16,9);weak(36,83,38,28)
# Furnace scarab
start(43,44)
for j in range(3):
 pair([(6,16+j*6),(16,7+j*8),(20,3+j*15),(17,15+j*9),(11,22+j*6)],G,solid=True)
 pair([(9,16+j*6),(16,9+j*8),(19,6+j*15)],W)
pair([(0,16),(0,1),(4,6),(3,12),(9,9),(7,16)],G,solid=True)
pair([(7,24),(12,35),(6,42),(8,35),(2,30)],G,solid=True)
mask(20,11)
for j in range(3):pair([(1,30+j*3),(7,33+j*3)],T,2)
gun(c,34,4);weak(50,43,44,17)
# Orbital grinder: hopper, crank and rotating toothed maw.
start(96,44)
d.polygon([(24,1),(71,1),(61,14),(34,14)],G)
d.rectangle((23,1,72,4),G,K);d.line((24,2,71,2),W)
for x in range(32,64,5):locus=x+2 if x<48 else x-2;d.line((x,5,locus,10),T,2)
d.rounded_rectangle((7,12,84,38),5,G,K)
d.rectangle((8,17,84,32),T)
for j in [14,19,30,35]:d.line((9,j,82,j),K,2)
for x in [15,20,25,57,62,67,72,77]:
 d.rectangle((x,12,x+3,36),G,K);d.line((x+1,14,x+1,24),W)
d.line((81,24,90,24,90,7,82,7),G,4);d.rectangle((76,4,94,9),G,K);d.line((78,5,92,5),W)
d.line((9,21,2,21,2,12,6,9),G,3)
for x in [18,61]:
 d.rectangle((x,36,x+12,41),G,K);d.line((x-2,41,x+15,41),W)
for i in range(16):
 t=i*math.pi/8
 d.line((40+15*math.cos(t),25+15*math.sin(t),40+19*math.cos(t),25+17*math.sin(t)),G,3)
ball(40,25,16,G);ball(40,25,14,T);ball(40,25,12,K)
for s in [-1,1]:
 d.polygon([(40+s*2,22),(40+s*8,17),(40+s*7,22)],G)
for x in range(31,50,3):
 d.polygon([(x-1,24),(x+1,24),(x,27+int(x%2))],W)
 d.polygon([(x-1,32),(x+1,32),(x,29)],W)
weak(42,96,44,36)

gallery()

