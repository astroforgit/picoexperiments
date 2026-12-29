"""Convert the supplied DOS archives into stock Atari banks and room records."""
import os,struct,sys,zipfile
from pathlib import Path
from PIL import Image,ImageFont,ImageDraw
from pickups import icon11,labels
z=zipfile.ZipFile(os.environ.get('ARCHIVE','../ocfull.zip'))
d=z.read('RESOURCE.DES')
raw={i:z.read('RESOURCE.'+str(i)) for i in [1,4,5]}
def off(i):
 a,b=struct.unpack_from('<HH',d,i*16+12)
 return a*65536+b
def res(i):
 k=1 if i<138 else 4 if i<238 else 5
 return raw[k][off(i):off(i+1) if i not in (137,237,279) else None]
def frames(i):
 a=res(i);p=0;out=[]
 while p<len(a):
  w,h=struct.unpack_from('<HH',a,p);p+=4
  assert 0<w*h<=len(a)-p
  out.append(Image.frombytes('P',(w,h),a[p:p+w*h]));p+=w*h
 return out
tiles=frames(137)
pal=bytearray(b*4 for b in res(27))
def color(rgb):
 return min(range(1,256),key=lambda j:sum((pal[j*3+k]-rgb[k])**2 for k in range(3)))
white=color((255,255,255));gold=color((255,196,40));green=color((0,255,128));red=color((255,32,12))
xe='--xe' in sys.argv
station='--station' in sys.argv
root=Path('../xe/gen' if xe else '../station/gen' if station else 'gen');root.mkdir(exist_ok=True)
inc=(root/'data.inc').open('w')
def table(name,values):
 print(name,file=inc)
 for i in range(0,len(values),24):print(' dta '+','.join(map(str,values[i:i+24])),file=inc)
sprites=[]
def mark(name):
 print(name,'=',len(sprites),file=inc)
def sprite(im):
 sprites.append(im)
for step in range(2):
 for j in range(8):
  im=Image.new('P',(16,16));feet=frames(4)[j*4+step*2];body=frames(3)[j]
  im.paste(feet,((16-feet.width)//2,(16-feet.height)//2))
  im.paste(body,((16-body.width)//2,(16-body.height)//2),Image.frombytes('L',body.size,bytes(255 if b else 0 for b in body.tobytes())))
  sprite(im)
mark('boom')
for f in frames(6)[1:9:2]:sprite(f)
mark('gifts')
for j in [6,9,13,19,1,2,4,16]:sprite(frames(16)[j])
mark('dot')
for c in [gold,red,green,white]:
 im=Image.new('P',(6,6));dr=ImageDraw.Draw(im);dr.ellipse((0,0,5,5),fill=c);dr.rectangle((2,2,3,3),fill=white);sprite(im)
mark('plasma')
sprite(frames(14)[0])
mark('flame')
sprite(frames(18)[4].resize((8,8),0))
mark('gate')
im=Image.new('P',(16,16));dr=ImageDraw.Draw(im);dr.rectangle((0,0,15,15),outline=green);dr.polygon([(3,7),(7,12),(13,3),(7,9)],fill=white);sprite(im)
# DOS .ROM sprite numbers index the resource sets, not the AI type.
art={3:83, **{k:k+80 for k in range(5,31)},35:72,36:73,37:74,
     38:75,39:96,41:76,42:78,45:81,47:60,50:63,52:65,54:67}
used=sorted(art.keys()-{6,7,15,17,23})
styles=[[0]*57 for _ in range(7)]
shapes={}
for k in used:
 fs=frames(art[k])
 f=fs[0]
 if k==52:f=f.crop((1,1,15,15))
 if k==45:f=f.resize((12,14),0)  # compact escort in 2N
 w,h=f.size
 shapes[k]=(w,h)
 base=len(sprites)
 sprite(f)
 animated=k in (8,13,14,16,18,20,21,22,38,41,54) and len(fs)>1
 if animated:sprite(fs[1])
 ai=2 if k in (35,36,39,42,47,50,52) else 0 if k in (5,8,9,13,14,16,20,21,22,37,38,41,54) else 1
 for row,val in zip(styles,[base,int(animated),w//4,h//2,(w+3)//4+1,h//2+2,ai]):row[k]=val
for name,col in zip(['picid','animated','halfx','halfy','radiusx','radiusy','aitype'],styles):table(name,col)

ids=list(range(186,280))
names=[d[i*16+4:i*16+6].decode() for i in ids]
rooms=[]
def clamp(x,l,h):return max(l,min(h,x))
for index,i in enumerate(ids):
 a=res(i);m=bytearray()
 walls=[struct.unpack_from('<4h',a,1933+j*8) for j in range(a[1932])]
 p=1933+len(walls)*8;p+=1+a[p]*8
 objects=[struct.unpack_from('<50h',a,p+1+100*j) for j in range(a[p])]
 p+=1+100*a[p]
 free={(x,y) for x in range(1,39) for y in range(1,23) if not any(l<=8*x+4<=r and t<=8*y+4<=b for l,t,r,b in walls)}
 def near(x,y,area):
  return min(sorted(area),key=lambda q:(q[0]*8+4-x)**2+(q[1]*8+4-y)**2)
 sx,sy,face=struct.unpack_from('<3h',a)
 start=near(sx+15,sy+15,free)
 seen={start};todo=[start]
 for x,y in todo:
  for q in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]:
   if q in free-seen:seen.add(q);todo.append(q)
 assert len(seen)>40,(i,len(seen))
 for y in range(24):
  for b in range(5):m.append(sum(1<<j for j in range(8) if (8*b+j,y) in seen))
 sec=int(names[index][0]);letter=ord(names[index][1])-96
 m+=bytes([4*start[0]+2,8*start[1]+4,(face*2+4)%8,sec,letter,0,0,0])
 exits=[]
 for j in range(3):
  l,t,r,b,side,num=struct.unpack_from('<6h',a,p+j*16)
  if not num:continue
  name=str(sec)+chr(num+96)
  if name not in names or name==names[index]:continue
  x,y=near((l+r)//2,(t+b)//2,seen)
  if (x,y) not in [(u,w) for u,w,k in exits]:exits.append((x,y,names.index(name)))
 boss=not exits
 if boss:exits=[(*near(160,0,seen),index+1)]
 row=bytearray(10)
 for j,(x,y,k) in enumerate(exits):row[3*j:3*j+3]=bytes([4*x+2,8*y+4,k])

 objects_now=[];tunnels=[]
 for j,o in enumerate(objects):
  kind,typ=o[:2]
  if typ==7:continue  # scenery and overlays
  if typ==10:
   # All generator records reference one of four 100-byte templates.
   num=o[17]-1
   assert 0<=num<4
   template=struct.unpack_from('<50h',a,len(a)-424+100*num)
   k=a[-24+2*num]
   if not k: # rooms 3N and 3O have a blank fourth template
    k=a[-20];template=struct.unpack_from('<50h',a,len(a)-224)
   x,y=o[18:20]
   hp=template[43]
  else:
   k=a[p+64+2*j];x,y=o[9:11];hp=o[43]
  w,h=shapes[k]
  # Sprite centres in half-pixels horizontally and scanlines vertically.
  record=template if typ==10 else o
  l,t,r,b=record[4:8]
  # Retain collision bounds in source pixels. The engine converts X to
  # double pixels and includes the projectile half-width at test time.
  bw=clamp(r-l+1,1,w);bh=clamp(b-t+1,1,h)
  ent=[clamp((x+w//2)//2,w//4,160-(w+3)//4),clamp(y+h//2,h//2,192-h//2),k,max(1,hp),bw,bh]
  if typ==10:
   # Convert inferred 70 Hz DOS period and start delay to PAL frames.
   period,amount,delay=o[12:15]
   assert 0<amount<256 and period>0
   vx,vy=template[11:13]
   # Chase templates store signed fixed-point velocities in sixteenths.
   if abs(vx)>80 or abs(vy)>80 or max(abs(vx),abs(vy))<8:vx=vy=0
   tunnels.extend(ent+[amount,max(1,round(period*5/7)),*struct.pack('<H',max(1,round(delay*5/7))),vx&255,vy&255])
  else:objects_now.extend(ent)
 row[9]=len(objects_now)//6
 row.extend(objects_now);row.append(len(tunnels)//12);row.extend(tunnels)
 assert row[9]<=32 and len(tunnels)<=8*12 and len(row)<128
 assert 0<row[9]+sum(tunnels[6::12])<256

 assert len(m)==128
 rooms.append((struct.unpack_from('<960H',a,12),bytes(m+row).ljust(256,b'\0')))
import own_rooms
for k in own_rooms.ROOMS:
 head,row=own_rooms.encode(k,shapes)
 rooms[k]=(rooms[k][0],(head+row).ljust(256,b'\0'))
table('sectors',[j for j,n in enumerate(names) if n[1]=='a'])
# Stock XL/XE: one 8 KiB cartridge bank per room. 2 bits per colour clock.
import numpy as np
B=8192
rom=bytearray([255])*(B*128)
def put(bank,offset,data):
 assert offset+len(data)<=0x1f00
 rom[B*bank+offset:B*bank+offset+len(data)]=data
def pack(a):
 a=np.asarray(a,dtype=np.uint8)
 return ((a[:,::4]<<6)|(a[:,1::4]<<4)|(a[:,2::4]<<2)|a[:,3::4]).tobytes()
rgb=np.frombuffer(pal,np.uint8).reshape(256,3).astype(float)
luma=rgb@np.array([.27,.56,.17])
# Arcade sheet conversion, from the four-by-four source into ANTIC colour indices.
sheet=Image.open('arcade.png').convert('RGB')
cells=[]
for k in range(16):
 x=k%4;y=k//4
 rect=(x*314,[0,296,575,920][y],min(1254,(x+1)*314),[296,575,920,1254][y])
 cell=sheet.crop(rect)
 bb=cell.convert('L').point(lambda i:255 if i>48 else 0).getbbox()
 cells.append(cell.crop(bb))
def icon(k,w,h):
 c=np.array(cells[k].resize((w,h),Image.BOX),dtype=float)
 # Black, teal, amber and ivory in conceptual order.
 target=np.array([[0,0,0],[10,136,135],[255,110,5],[255,248,235]])
 return np.argmin(((c[:,:,None,:]-target)**2).sum(axis=3),axis=2).astype('uint8')
def placepic(im,k,x,y,w,h):
 pic=Image.fromarray(icon(k,w,h))
 im.paste(pic,(x,y),pic.point(lambda i:255 if i else 0))
ART=Path('../art')
INK=np.array([[0,0,0],[10,136,135],[255,110,5],[255,248,235]])
def inks(im):
 c=np.asarray(im.convert('RGB')).astype(int)
 d=((c[:,:,None,:]-INK)**2).sum(axis=3)
 assert not d.min(axis=2).any(),'colours outside the four inks'
 return d.argmin(axis=2).astype('uint8')
def monster(kind,frame,w,h):
 """A drawing made for this monster, or None. See ART-BRIEF.md."""
 p=ART/'monsters'/('m%02d.png'%kind)
 if station and (ART/'station'/'monsters'/p.name).exists():p=ART/'station'/'monsters'/p.name
 if not p.exists():return None
 im=Image.open(p).convert('RGBA')
 frame=min(frame,im.width//w-1)
 im=im.crop((frame*w,0,frame*w+w,h));assert im.size==(w,h)
 solid=np.asarray(im)[:,:,3]>0
 a=np.where(solid,inks(im),0).astype('uint8')
 # A steel body of the first edition would vanish on the dark floor: make it flesh.
 if station and 'station' not in p.parts and (a==1).sum()>(a==2).sum():a=np.choose(a,[0,2,1,3]).astype('uint8')
 return a,solid
# The marine aiming up-right. Turning the upright figure by 45 degrees breaks it into single
# pixels, so this one is drawn. Quarter turns give the other diagonals. T, A, W as in pickups.py.
DIAGONAL=['......WW','..WW.WWW','.TWTWWW.','.WWWTW..','..WWWTW.','TWTWWWW.','..W.WT..','..T.....']
# Name of a drawing in ../art/hero, or '' for the marine. HERO=pig ./build.sh tries another one.
HERO=os.environ.get('HERO','')
def rompic(a):
 return pack(np.choose(a,[0,3,1,2]))
if station:
 sys.path.insert(0,'../station')
 import look
roomink=[3,0,1,2] if station else [0,3,1,2]
walltiles=[icon(k,12,12) for k in range(12,16)]
for tile in walltiles:
 tile[0,:]=0;tile[:,0]=0
 tile[1,1:5]=3
 tile[2,2]=tile[9,9]=0
sys.path.insert(0,'../xe')
from themes import panels
# Four tiles for each sector, from the most common to the rarest (5, 4, 3 and 1 of 13).
# Drawings in ../art/walls replace the built-in panels.
designs=[[t[k] for k in (3,0,2,1)] for t in panels(walltiles)]
for s in range(8):
 path=ART/'walls'/('s%d.png'%(s+1))
 if path.exists():
  strip=inks(Image.open(path));assert strip.shape==(12,48)
  designs[s]=[strip[:,12*k:12*k+12] for k in range(4)]
if xe:
 (root/'themes.bin').write_bytes(bytes(rompic(t)[y*3+x] for theme in designs for t in theme
                 for v in range(0,12,4) for x in range(3) for y in range(v,v+4)))
for j,(ids,meta) in enumerate(rooms):
 walltiles=designs[meta[123]-1]
 # Keep every traversable cell exact. Draw a new maintenance deck around it.
 free=np.unpackbits(np.frombuffer(meta[:120],np.uint8),bitorder='little').reshape(24,40).astype(bool)
 floor=np.repeat(np.repeat(free,4,0),4,1)
 wall=~floor
 bg=np.zeros((96,160),np.uint8)
 for y in range(0,96,12):
  for x in range(0,160,12):
   t=(x//12*3+y//12*7+j)%13
   tile=walltiles[3 if t==4 else 2 if t%5==1 else 1 if t%3==0 else 0]
   bg[y:y+12,x:x+12]=tile[:,:min(12,160-x)]
 bg[floor]=0
 edge=wall&(np.roll(floor,1,1)|np.roll(floor,1,0)|np.roll(floor,-1,1)|np.roll(floor,-1,0))
 bg[edge]=1
 bg[wall & np.roll(edge,1,1) & ~edge]=0
 bg[wall & np.roll(edge,1,0) & ~edge]=0
 bg[wall&np.roll(floor,-1,0)&(np.indices(bg.shape)[1]%12<3)]=3
 # Empty lanes leave the high contrast colours for shots and moving objects.
 for y in range(14,92,16):
  for x in range(12,155,20):
   if floor[y-5:y+5,x-6:x+6].all():
    bg[y,x]=1
    if (x//20+y//16+j)%4==0:
     bg[y,x-1:x+2]=1;bg[y-1:y+2,x]=1
 for k in range(3):
  x,y=meta[128+k*3:130+k*3]
  if not x:continue
  y//=2
  if x>140 or x<20:
   cx=155 if x>140 else 4
   bg[y-5:y+6,cx-3:cx+4]=0
   for z in range(-4,5):
    bg[y+z,cx+(1 if x>140 else -1)*(2-abs(z))]=2
  elif y<12 or y>82:
   cy=91 if y>82 else 4
   bg[cy-3:cy+4,x-5:x+6]=0
   for z in range(-4,5):
    bg[cy+(1 if y>82 else -1)*(2-abs(z)),x+z]=2
 if j in [8,22,51,60,93]:
  bg[4:84,8:152]=0
 if station:
  exits=[(meta[128+k*3],meta[129+k*3]) for k in range(3) if meta[128+k*3]]
  bg=look.room(free,j,meta[123],exits,j in [8,22,51,60,93])
 put(j+1,0,pack(np.choose(bg,roomink))+bytes(3840)+meta)
def font(size):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',size)
for j,title in enumerate(['FIRE TO START','GAME OVER','MISSION COMPLETE']):
 im=Image.new('L',(160,192),0);dr=ImageDraw.Draw(im);dr.fontmode='1'
 def centered(y,txt,h,c):
  dr.text((80,y),txt,fill=c,font=font(h),anchor='mm')
 # Tall two-tone lettering survives the stock display's wide pixels.
 for word,top,high,wide in (('MASZYNKA',4,29,148),('DO MIĘSA',36,28,104)):
  titlemask=Image.new('L',(260,50))
  ImageDraw.Draw(titlemask).text((130,25),word,font=font(29),anchor='mm',fill=255)
  titlemask=titlemask.crop(titlemask.getbbox()).resize((wide,high),Image.BOX).point(lambda i:255 if i>110 else 0)
  left=(160-wide)//2
  im.paste(1,(left+2,top+3,left+2+wide,top+3+high),titlemask)
  for y in range(high):
   im.paste(3 if y<12 else 2,(left,top+y,left+wide,top+y+1),titlemask.crop((0,y,wide,y+1)))
 placepic(im,9,59,61,42,72)
 placepic(im,8,13,88,26,44)
 placepic(im,8,121,88,26,44)
 for x,y in [(19,69),(45,77),(113,65),(137,79),(53,119),(104,104)]:
  dr.point((x,y),fill=3)
 picture=ART/'title'/'title.png'
 if station and (ART/'station'/'title'/'title.png').exists():picture=ART/'station'/'title'/'title.png'
 if picture.exists():im.paste(Image.fromarray(inks(Image.open(picture))),(0,0))
 dr.line((12,137,147,137),fill=1)
 centered(151,title,12,2)
 centered(168,['L/R SECTOR    U/D SKILL','CONTINUE OR QUIT','FIRE FOR MENU'][j],9,3)
 if not j:centered(184,'SELECT   ITEM GUIDE',8,1)
 put(122+j,0,pack(np.choose(np.asarray(im),[0,3,1,2])))
# SELECT on title shows the very same pickup glyphs as the playfield.
im=Image.new('L',(160,192),0)
dr=ImageDraw.Draw(im);dr.fontmode='1'
centered(14,'FIELD SUPPLIES',13,2)
dr.line((7,27,152,27),fill=1)
for k,name in enumerate(labels):
 x=6+76*(k//4);y=30+27*(k%4)
 im.paste(Image.fromarray(icon11(k)).resize((12,24),0),(x,y))
 dr.text((x+15,y+12),name,font=font(10),fill=3,anchor='lm')
centered(144,'KILLER   MEGABOMB',9,2)
centered(157,'1 UP    BONUS',9,2)
dr.line((7,166,152,166),fill=1)
centered(179,'RELEASE SELECT',9,2)
put(121,0,rompic(np.array(im)))
mark('glints')
sprites.extend(sprites[20:28])
mark('gateflash')
sprite(sprites[34])
# Compile even the largest bosses. The first 64 frames and the remaining
# frames use separate indexed tables to keep descriptor lookup cheap.
planes={}
blocks=[]
count=len(sprites)
desc=bytearray(16*count+count)
print("heights = desc +",16*count,file=inc)
assert 64<count<=128
for n,im in enumerate(sprites):
 w=im.width;h=max(1,im.height//2)
 ww=w//2
 drawn=None
 if n<16:
  hero=icon(0,8,8)
  hero[2:4,2:6]=3;hero[3,3:5]=1
  hero[4,1:7]=3;hero[1:3,3:5]=3
  pilot=Image.fromarray(hero)
  ink=np.array(pilot.rotate(-45*(n%8),resample=Image.NEAREST))
  if n>=8:ink[6,3:5]=2
  arrow=[(3,0),(6,1),(7,3),(6,6),(4,7),(1,6),(0,4),(1,1)][n%8]
  ink[arrow[1],arrow[0]]=3
  if n%2:
   ink=np.array([['.TAW'.index(c) for c in row] for row in DIAGONAL],dtype=np.uint8)
   if n>=8:ink[4,2]=ink[5,3]=2
   ink=np.rot90(ink,-(n%8//2)).copy()
  if HERO:
   sheet=Image.open(ART/'hero'/(HERO+'.png')).convert('RGBA');assert sheet.size==(64,16)
   sheet=sheet.crop((n%8*8,n//8*8,n%8*8+8,n//8*8+8))
   solid=np.asarray(sheet)[:,:,3]>0
   drawn=np.where(solid,inks(sheet),0).astype('uint8'),solid
  if station:drawn=look.hero_boss(n)[1:]
 elif n in (34,count-1):
  ink=np.array([[int(v) for v in row] for row in
   ['00222200','02033020','00333300','03300330',
    '00033000','00333300','02300320','00222200']],dtype=np.uint8)
  if n==count-1:ink=np.choose(ink,[0,1,3,2])
 elif 20<=n<28 or n>=80:
  w=22;ww=11;h=11
  ink=icon11(n-80 if n>=80 else n-20,n>=80)
 elif n>=35:
  kind=next(k for k in used if styles[0][k]<=n<=styles[0][k]+styles[1][k])
  variant={8:3,13:1,14:4,20:5,21:4,22:1,18:7,5:2,35:9,36:11,42:10,47:10,50:9,10:7,11:6,12:10,24:10}.get(kind,1+kind%7)
  big=kind in (35,36,42,47,50)
  drawn=monster(kind,n-styles[0][kind],ww-8 if big else ww,h-4 if big else h)
  ink=icon(variant,ww,h)
  if n!=styles[0][kind]:
   if variant in (3,6):ink=np.rot90(ink,2)
   else:ink=np.roll(ink,1,0);ink[0]=0
  if ww<=8:
   if kind==45:
    ink=np.array([[int(v) for v in row] for row in ("002200","123321","232232","122221","011110","120021","300003")],dtype=np.uint8)
   ink[h//2,ww//2]=3
   if variant==3:
    # Preserve the open eye and two side fins at 7x7 resolution.
    ink=np.array([[int(v) for v in row] for row in
      ['0020200','0222220','2200022','2033302','2200022','0222220','0200020']],dtype=np.uint8)
    if n!=styles[0][kind]:
     ink[6]=[0,0,2,0,2,0,0];ink[0]=[0,2,0,0,0,2,0]
    ink=np.asarray(Image.fromarray(ink).resize((ww,h),0))
 else:
  f=np.asarray(im.resize((ww,h),0))
  ink=np.where(f==0,0,np.where(luma[f]>100,3,2))
 # A two-update step can move the boss four colour clocks or two
 # bitmap rows between uses of a buffer. Black padding erases the
 # previous silhouette as the new one is drawn in the open hangar.
 selfclean=35<=n<80 and kind in (35,36,42,47,50)
 if selfclean:
  ink=np.pad(drawn[0] if drawn else icon(variant,ww-8,h-4),((2,2),(4,4)))
  if station:
   # The border must stay plain floor: it erases the trail. The outline ends at the edge of the drawing.
   body=np.pad(drawn[1] if drawn else ink[2:-2,4:-4]!=0,((2,2),(4,4)));q=np.pad(body,1)
   keep=body|q[:-2,1:-1]|q[2:,1:-1]|q[1:-1,:-2]|q[1:-1,2:]
   keep[:2]=keep[-2:]=False;keep[:,:4]=keep[:,-4:]=False
   ink[~keep]=1
 elif drawn:ink=drawn[0]
 opaque=drawn[1] if drawn and not selfclean else ink!=0
 if station and (20<=n<28 or n>=80 and n!=count-1):
  ink=np.where(ink==1,3,ink);opaque=np.ones_like(opaque)
  for cy in (0,-1):
   for cx in (0,-1):opaque[cy,cx]=False
 ink=np.choose(ink,roomink)
 # Black outline masks out the walls where silhouettes cross a door.
 p=np.pad(opaque,1)
 opaque=opaque|p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:]
 if selfclean:opaque[:]=True
 for align in range(4):
  width=(w//2+align+3)//4
  pad=((0,0),(align,width*4-w//2-align))
  mask=pack(np.pad((~opaque)*3,pad,constant_values=3))
  # Pixels outside the figure must add nothing.
  pixels=pack(np.pad(np.where(opaque,ink,0),pad))
  if 35<=n<80:
   assert (width>=11)==selfclean
   if selfclean:mask=bytes(len(mask))
  if xe:planes[n,align]=(mask,pixels)
  code=bytearray()
  # Y addresses six complete rows per window. Reuse A on solid runs.
  for y in range(h):
   if y and y%6==0:code+=bytes([0x20,0,0x20])
   prev=acc=None
   for x in range(width):
    i=y*width+x
    if mask[i]==255:continue
    if prev==x-1:code.append(0xc8)  # INY
    else:code+=bytes([0xa0,(y%6)*40+x])
    prev=x
    if mask[i]:
     code+=bytes([0xb1,0x84,0x29,mask[i]])
     if pixels[i]:code+=bytes([0x09,pixels[i]])
     acc=None
    elif acc!=pixels[i]:
     acc=pixels[i]
     code+=bytes([0xa9,acc])
    code+=bytes([0x91,0x84])
  code.append(0x60)
  blocks.append((code,n*4+align,width))
  desc[16*count+n]=h
# Bank 120 is reserved for the shared feature code.
ends=[0]*25
for data,k,width in sorted(blocks,key=lambda t:-len(t[0])):
 b=next(i for i,e in enumerate(ends) if e+len(data)<=0x1f00)
 put(95+b,ends[b],data)
 ptr=0xa000+ends[b]
 start,stride=(k,256) if k<256 else (1024+k-256,(count-64)*4)
 for i,v in enumerate([width,95+b,ptr&255,ptr>>8]):desc[start+i*stride]=v
 ends[b]+=len(data)
print('extra_stride =',(count-64)*4,file=inc)
print('Sprites:',sum(ends),'bytes in',sum(bool(e) for e in ends),'banks')
(root/'cart.bin').write_bytes(rom)
(root/'desc.bin').write_bytes(desc)
if station:
 with (root/'hero.inc').open('w') as out:
  frames16=[look.hero_players(n) for n in range(16)]
  print('herolo\n :16 dta <(heroframes+#*54)\nherohi\n :16 dta >(heroframes+#*54)\nheroframes',file=out)
  for f in frames16:
   for col in f:print(' dta '+','.join(map(str,col)),file=out)
  print('herobits',file=out)
  for n in range(16):print(' dta '+','.join(map(str,look.hero_boss(n)[0])),file=out)
inc.close()

if xe:
 from assets import build
 build(root,rooms,styles,blocks,desc,planes,rom,[rompic(t) for t in walltiles])
