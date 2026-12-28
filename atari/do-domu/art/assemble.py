"""Assemble the original illustrated atlases into VBXE strips. Run from art/."""
import numpy as np
from PIL import Image, ImageEnhance, ImageOps
from spec import SPEC, OBSTACLES
from math import sin,cos,pi
def blank(w,h):return Image.new('RGBA',(w,h))
def src(n):return Image.open('source/'+n+'.png').convert('RGBA')
def trim(a):
 b=a.getchannel('A').point(lambda x:255 if x>118 else 0).getbbox()
 return a.crop(b) if b else a
def parts(n,X,Y):
 a=src(n)
 return [trim(a.crop((x,y,u,v))) for y,v in zip(Y,Y[1:]) for x,u in zip(X,X[1:])]
def scale(a,w,h):
 a=a.resize((int(w),int(h)),Image.Resampling.LANCZOS)
 b=ImageEnhance.Contrast(ImageEnhance.Sharpness(a).enhance(1.7)).enhance(1.07)
 b.putalpha(a.getchannel('A').point(lambda x:255 if x>=115 else 0))
 return b
def put(a,b,x,y):
 a.alpha_composite(b,(round(x-b.width//2),round(y-b.height)))
 return a
def strip(n,frames):
 w,h,k,_=SPEC[n]
 assert len(frames)==k,n
 a=blank(w*k,h)
 for i,b in enumerate(frames):
  assert b.size==(w,h),n
  a.paste(b,(i*w,0))
 a.save(n+'.png')
def lean(a,d,pivot=1):
 return a.transform(a.size,Image.Transform.AFFINE,(1,d/a.height,-pivot*d,0,1,0))
def body(s,w=32,W=22,H=34,x=0,y=0,d=0):
 a=blank(w,48)
 put(a,scale(s,W,H),w//2+x,44+y)
 a=lean(a,d)
 return a
def shade(a):
 b=blank(*a.size)
 # Flatten silhouette of the soles into a contact shadow
 foot=trim(a.crop((0,35,a.width,45)))
 shadow=Image.new('RGBA',(min(18,foot.width+2),3),(18,16,36))
 shadow.putalpha(foot.getchannel('A').resize(shadow.size).point(lambda x:255 if x>28 else 0))
 put(b,shadow,a.width//2,45)
 return Image.alpha_composite(b,a)

from street import street
street()
H=parts('original',list(range(0,1537,256)),list(range(0,1025,256)))
C=parts('cast',[0,300,610,945,1246],[0,325,664,888,1262])
C[13:]=parts('cast',[300,563,871,1246],[888,1262])
S=[0,1,2,1,0,-1,-2,-1]
B=[0,1,0,-1,0,1,0,-1]
E=parts('events',[0,315,620,940,1254],[0,378,670,1000,1254])
def light(a,b):
 z=ImageEnhance.Brightness(a).enhance(b)
 z.putalpha(a.getchannel('A'))
 return z
def patch(a,box,dx=0,dy=0,b=1,angle=0):
 t=a.crop(box)
 a.paste((0,0,0,0),box)
 a.alpha_composite(light(t.rotate(angle),b),(box[0]+dx,box[1]+dy))
 return a
# Keep the original drawn heads throughout the walk and sway cycles.
Z=parts('comic_actions',[0,390,820,1254],[0,365,770,1254])
hat=scale(Z[0],14,7)
idle=[]
for i,j in enumerate([2,4,5,4,3,1,0,1]):
 a=body(H[j],W=[26,26,28,26,26,26,28,26][i],H=34-abs(S[i])//2,d=S[i])
 if idle:a.paste(idle[0].crop((0,36,32,48)),(0,36))
 idle.append(shade(a))
strip('hero_idle',idle)
walk=[]
for r,n in enumerate(['down','up','side'],1):
 f=[]
 for i,j in enumerate([0,1,2,3,4,5,2,1]):
  a=body(H[6*r+j],W=27 if r==3 else 28,H=34+B[i],d=([0,1,1,0,-2,-4,-3,-1][i] if r==3 else S[i]),x=0 if r==3 else S[i]//2)
  f.append(shade(a))
 walk.append(f)
 strip('hero_'+n,f)
for n,ids in [('thug_idle',[0,0,0,1,1,0]),('thug_swing',[0,1,1,3,3,2])]:
 strip(n,[shade(body(C[j],W=24 if j!=2 else 29,H=[31,30,31,34,35,30][i] if n.endswith('swing') else [31,30,29,30,31,32][i],d=[0,1,0,-1,-2,-1][i])) for i,j in enumerate(ids)])
town=parts('town',[0,415,828,1254],[0,373,766,1254])
from street import lettering
estate=parts('estate',[0,420,834,1254],[0,416,855])
estate+=parts('estate',[0,526,852,1254],[855,1254])
rug=[]
for i,dx in enumerate([0,1,0,-1,0,2,-2,1]):
 a=put(blank(32,48),scale(estate[0],24,27),16,47)
 patch(a,(9,43,23,46),dx,[0,0,-1,0,1,-1,-2,0][i])
 if i>=5:
  patch(a,(9,25,23,42),dx,0,1,dx*3)
  put(a,scale(estate[8],6+i%3,6),[25,26,27][i-5],40-(i-5)*4)
 rug.append(a)
strip('ob_trzepak',rug)
yard=parts('yard',[0,625,1254],[0,375,860])
parked=[]
sedan=light(ImageEnhance.Color(scale(trim(src('tarp')),46,23)).enhance(.35),.74)
for i in range(8):
 car=sedan.copy()
 if i>=5:
  wave=[-1,2,-2][i-5]
  car=car.transform(car.size,Image.Transform.AFFINE,(1,0,0,wave/23,1,-wave),Image.Resampling.NEAREST)
  patch(car,(27,14,37,19),0,-abs(wave),.95,6*wave)
 parked.append(put(blank(56,48),car,28,46))
strip('ob_parked',parked)
for k,n in enumerate(('planter','stall','hedge','crates','lamp')):
 base=blank(32,48)
 if k==4:put(base,scale(estate[2],11,43),16,46)
 else:
  z=scale(estate[1] if k==1 else yard[[0,2,1,3][k]],24,27)
  plant=light(ImageEnhance.Color(z).enhance(.66),.79)
  if k in (0,2):
   pixels=np.array(plant)
   # Use a compact green ramp shared by all idle and reaction frames.
   colors=np.array([[22,86,52],[34,126,64],[62,166,78],[118,202,96]],dtype='uint8')
   y,x=np.indices((27,24))
   leaves=(y<(10 if k==0 else 15))&(pixels[:,:,3]>0)
   rank=np.clip((np.asarray(z.convert('L'),int)+np.maximum(0,6-y)*12)//53,0,3)
   pixels[leaves,:3]=colors[rank[leaves]]
   if k==0:
    for x0,y0 in [(6,6),(12,4),(16,7)]:
     pixels[y0:y0+2,x0:x0+2,:3]=(244,58,50)
    for x0,y0 in [(9,7),(14,6),(18,4)]:
     pixels[y0:y0+2,x0:x0+2,:3]=(252,244,218)
   plant=Image.fromarray(pixels)
  if k==1:
   # Mint enamel, striped shutter and a row of papers behind the glass.
   m=np.array(plant)
   val=np.array(plant.convert('L'),dtype=float)
   m[:,:,:3]=np.clip(val[:,:,None]*[.90,1.14,1.01]+[0,38,19],0,255)
   m[9:15:2,4:20,:3]=(133,188,153)
   m[10:15:2,4:20,:3]=(49,92,76)
   m[15:20,4:20,:3]=(28,44,58)
   for x,ink in [(5,(182,73,55)),(10,(53,74,108)),(15,(99,67,48))]:
    m[15:19,x:x+4,:3]=(224,213,178)
    m[15,x:x+4,:3]=ink
    m[17,x:x+2,:3]=(75,70,64)
   plant=Image.fromarray(m)
   lettering(plant,'KIOSK',3,2,(242,240,189,255),(31,68,64,255))
  put(base,plant,16,47)
 f=[]
 for i,dx in enumerate([0,0,0,0,0,-2,2,-1]):
  a=base.copy()
  box=[(10,23,15,27),(10,31,16,34),(12,23,17,27),(11,22,16,24),(10,6,22,17)][k]
  b=[.92,1.16,1.32,1.1,.84,1.15,.42,1.22][i]
  a.paste(light(a.crop(box),b),box[:2])
  f.append(lean(a,dx*2))
 strip('ob_'+n,f)
# Reflect the open side of the rim, leaving a sliver of lid on the right.
rim=town[5]
half=scale(rim.crop((0,0,126,rim.height)),10,14)
hole=blank(24,24)
hole.paste(half,(2,5));hole.paste(ImageOps.mirror(half),(12,5))
put(hole,scale(rim.crop((166,50,335,208)),6,11),21,19)
holes=[]
for i in range(6):
 a=hole.copy()
 patch(a,(3+i,5,7+i,8),b=1.6)
 if i in (3,4):
  a.paste((251,216,103,255),(9,11,11,15-i))
  a.paste((251,216,103,255),(13,11,15,15-i))
 holes.append(a)
strip('manhole',holes)
falls=[]
for i in range(10):
 a=blank(48,48);put(a,holes[0],24,48)
 if i<7:
  t=scale(Z[[3,3,4,3,4,5,5][i]],[26,28,32,28,27,22,16][i],[32,33,29,30,26,18,15][i])
  y=[5,2,3,5,13,23,31][i]
  a.alpha_composite(t.crop((0,0,t.width,min(t.height,39-y))),(24-t.width//2,y))
 elif i<9:put(a,hat,24,16 if i==7 else 36)
 else:put(a,scale(C[12].crop((147,0,204,62)),6,7),24,30)
 falls.append(a)
strip('hero_fall',falls)

strip('fight',[body((ImageOps.mirror if i>3 else lambda a:a)(E[4+i%4]),48,26+i%3*3,27+B[i]*4,S[i],B[i]) for i in range(8)])
beaten=[]
for i in range(6):
 a=body(Z[6].crop((0,75,Z[6].width,Z[6].height)),48,23,21)
 put(a,scale(Z[2],13,6),21+round(3*cos(i*pi/3)),24+round(2*sin(i*pi/3)))
 beaten.append(a)
strip('beaten',beaten)
for j,n in enumerate(['home','car']):
 strip('keys_'+n,[put(blank(16,16),light(scale(C[10+j],w,14),b),8,15+B[i]) for i,(w,b) in enumerate(zip([15,12,7,10,14,12,6,11],[1.3,1,.85,1,1.2,1,.8,1]))])
def blink(a,box,i):
 a.paste(light(a.crop(box),[1,1.35,1.12,.66][i]),box)
 return a
def building(j):
 a=body(estate[3],48,40,44,y=2)
 if j in (1,2):
  b=body(estate[3+j],48,40,44,y=2)
  a.paste(b.crop((19,29,30,46)),(19,29))
 if j==3:blink(a,(10,14,19,21),1)
 return a
def vehicle(j):
 a=body(E[12+min(j,1)],48,39,22)
 if j==2:put(a,scale(H[19],13,15),24,39)
 if j==3:put(a,scale(Z[1],9,7),25,31)
 return a
strip('door',[blink(building(0),(22,27,26,30),i) for i in range(4)])

def waiting(i):
 a=vehicle(0)
 v=[0,1,3,2][i]
 for x,y in [(41,33),(6,34)]:
  warm=(255,178+v*21,70+v*33,255) if x>20 else (255,50+v*20,24,255)
  a.paste(warm,(x-1,y-1,x+2,y+2))
  a.putpixel((x,y),(255,253,189,255) if x>20 else (255,162,94,255))
  if v>1:a.putpixel((x+(-1 if x<20 else 1),y-2),warm)
 return a
strip('car',[waiting(i) for i in range(4)])
from PIL import ImageFilter
mask=Image.fromarray(np.uint8([[255 if x=='#' else 0 for x in line.strip()] for line in open('source/arrow.txt')]))
mask=mask.rotate(180).resize((12,11),Image.Resampling.NEAREST)
marks=[]
for i,y in enumerate([0,1,2,3,3,2,1,0]):
 alpha=Image.new('L',(16,16));alpha.paste(mask,(2,y+1))
 a=blank(16,16)
 a.paste((26,14,30,255),(0,0,16,16),alpha.filter(ImageFilter.MaxFilter(3)))
 a.paste((255,193+int(37*sin(i*pi/4)),44,255),(0,0,16,16),alpha)
 marks.append(a)
strip('mark',marks)
entrance=[]
for i,j in enumerate([0,0,0,0,1,2,2,2,0,3]):
 a=building(j)
 if i<8:
  b=scale(H[12+i%6],[17,18,17,19,18,15,12,8][i],[26,24,27,25,26,23,19,14][i])
  put(a,b,[18,22,17,23,24,24,24,24][i],47-max(0,i-3)*2)
  if i<5:put(a,scale(C[10],6,6),[28,30,27,29,30][i],29+i%2*4)
 entrance.append(a)
strip('door_enter',entrance)
cars=[]
for i,j in enumerate([0,1,1,1,2,2,2,3]):
 a=vehicle(j)
 if i<4:put(a,scale(H[18+i],19,29-i*2),14+i*4,46-i)
 if i in (4,5):put(a,scale(Z[1],9,8),24,24+i)
 if i==6:blink(a,(19,25,27,31),1)
 cars.append(a)
strip('car_enter',cars)
officers=parts('milicja',[0,441,885,1330,1774],[0,440,887])
strip('cop_walk',[shade(body(officers[j],W=[15,21,19,17][j],H=35+B[i],d=S[i]//2)) for i,j in enumerate([0,1,2,3,0,2,1,3])])
strip('cop_knock',[shade(body(officers[j],W=19 if j!=5 else 22,H=34,d=d)) for j,d in [(4,0),(5,3),(4,-1),(5,2),(6,-1),(6,2)]])
# Both walkers use the same source poses and baseline as their solo cycles.
escort=[]
for i,j in enumerate([0,1,2,3,0,2,1,3]):
 pair=blank(48,48)
 hero=shade(body(H[18+[0,1,2,3,4,5,2,1][i]],W=27,H=34,d=1))
 cop=shade(body(officers[j],W=[15,21,19,17][j],H=35))
 pair.alpha_composite(hero,(-2,0))
 pair.alpha_composite(cop,(18,0))
 escort.append(pair)
strip('cop_arrest',escort)
P=parts('props',[0,307,633,942,1254],[0,323,636,975,1254])
P[4:8]=parts('props',[0,298,643,944,1254],[323,636])
P[0]=estate[7]
for k,n in [(0,'granny'),(1,'accordion'),(6,'roadworks'),(10,'guard')]:
 w,h=[(20,25),(19,24),(21,25),(17,34),(18,21),(23,17),(21,18),(22,28),(17,28),(19,22),(17,27),(20,19)][k]
 f=[]
 for i in range(8):
  j=[0,1,2,1,-1,2,-3,1][i]
  r=[0,0,0,0,0,1,3,1][i]
  a=scale(P[k],w,h)
  def move(x,y,u,v,dx=0,dy=0,b=1,angle=0):
   t=tuple(round(q) for q in (x*w,y*h,u*w,v*h))
   patch(a,t,dx,dy,b,angle)
  a2=blank(32,48)
  if k==0:
   move(0,.54,.36,.91,r,-max(j,0)-r,1,-r*5)
   move(.35,.29,.88,.56,0,0,1+j*.05)
  elif k==1:
   u=a.crop((6,6,16,16));a.paste(scale(u,9+j,10),(6,6))
   if r:move(.16,0,.6,.35,0,0,.8,-r*5)
  elif k==2:
   move(.74,.27,1,.54,0,-max(0,j)-r*2,1.05,j*6)
  elif k==3:move(.26,0,1,.65,0,0,.24 if i==6 else 1+j*.12)
  elif k==4:move(.29,.01,.91,.39,0,-max(j,0)//2-r,1,4*j)
  elif k==5:move(.34,.26,.95,.85,0,-max(j,0)-r,1,-j*3)
  elif k==6:move(.31,0,.73,.36,0,0,[1,1.4,.88,.67,.87,1.4,.6,1.2][i])
  elif k==7:
   move(0,0,1,.61,j//2,0,1,j)
   if r:move(.55,.28,.8,.55,0,0,1.4)
  elif k==8:move(.23,.24,.8,.83,j//2,0,1+.07*j)
  elif k==9:move(.18,0,.77,.23,j//2,min(4,r*2),0 if r==3 else 1)
  elif k==10:move(.6,.58,1,1,0,-r,1.9 if r else .75+.1*j)
  elif k==11:
   move(.48,.62,1,1,0,-max(0,j),1,-5*j)
   if r:put(a2,scale(P[12],10,8),24,27-r*3)
  put(a2,a,16,44)
  if k in (3,6,7,9,10):a2=lean(a2,2*j if r else j)
  f.append(a2)
 strip('ob_'+n,f)
for k,n in enumerate(['pigeon','cat','rat','paper','drone']):
 f=[]
 for i in range(SPEC['am_'+n][2]):
  a=blank(SPEC['am_'+n][0],16)
  if k==4:
   for j in range(3):
    t=(i+3*j)*pi/4
    put(a,light(scale(C[10].crop((99,51,141,96)),3,3),1+.4*cos(t)),8+round(5*cos(t)),9+round(5*sin(t)))
  else:
   w,h=[(12,11),(18,12),(14,7),(12,8)][k]
   z=scale(P[12+k],w,h)
   if k==0 and i>=4:
    wing=z.crop((1,3,8,8)).rotate([20,-30,-70,-30][i-4],expand=True)
    put(a,z,8,14);put(a,wing,7,[12,9,8,9][i-4])
   else:
    if k==1:patch(z,(0,0,5,6),0,0,1,S[i]*10)
    if k==2:patch(z,(0,3,6,7),0,B[i])
    t=[([0,-16,0,-34]+[0]*4)[i],S[i]*2,B[i]*6,i*45][k]
    z=z.rotate(t,expand=k==3)
    put(a,z,a.width//2,15-abs(B[i]) if k!=3 else 14+S[i])
  f.append(a)
 strip('am_'+n,f)
def reaction(n,poses):
 frames=[]
 for i,(j,h,d) in enumerate(poses):
  a=body(H[j],W=26,H=h,d=d)
  if n=='hic' and i in (2,3,4):
   top=44-h; a.paste((0,0,0,0),(0,top,32,top+4)); put(a,scale(H[j].crop((46,42,110,60)),8,3),16,top+5)
   put(a,hat,16,5+abs(i-2)*2)
   put(a,scale(C[12].crop((152,0,204,62)),6,6),26,9+i)
  if n=='keys' and i:
   a=body(Z[8],W=26,H=h+4,d=d,y=[0,0,-1,-2,-1,0][i])
  if n=='bump' and i in [1,2]:put(a,scale(Z[2],19,6),16+i,12)
  frames.append(shade(a))
 strip('hero_'+n,frames)
reaction('hic',[(2,34,0),(2,30,0),(3,36,-1),(4,33,1),(3,32,0),(2,34,0)])
reaction('keys',[(2,34,0),(3,32,0),(3,35,1),(4,36,0),(3,35,1),(3,34,0)])
reaction('bump',[(3,34,0),(0,26,0),(5,30,0),(2,33,0)])
T=src('type')
button=scale(trim(T.crop((90,530,430,821))),20,20)
hud=scale(T.crop((39,838,1490,1007)),320,24).convert('RGB').convert('RGBA')
# Use an unmarked stone centre in the brass sockets
socket=light(button,.5)
socket.paste(light(hud.crop((12,5,26,19)),1.15),(3,3))
for i in range(8):put(hud,socket,76+i*22,22)
strip('hud',[hud])
logo=scale(trim(T.crop((0,0,1536,213))),238,37)
strip('logo',[put(blank(240,56),logo,120,37)])
flat=src('flat_cartoon').convert('RGB')
# Reserve a plain strip of midnight sky for the overlaid logo.
sky=flat.crop((650,1,950,25)).resize((320,232))
panel=flat.crop((0,0,flat.width,680)).resize((320,209),Image.Resampling.LANCZOS)
offset=232-panel.height
for y in range(8):
 row=panel.crop((0,y,320,y+1))
 panel.paste(Image.blend(sky.crop((0,y+offset,320,y+offset+1)),row,(y+1)/8),(0,y))
sky.paste(panel,(0,offset))
strip('title',[sky.convert('RGBA')])
sc=src('comic_sleep')
for k,n in enumerate(['home','jail']):
 z=sc.height//2
 base=sc.crop((0,k*z+4,sc.width,(k+1)*z-4)).resize((160,96)).convert('RGB')
 if not k:base=flat.crop((0,694,flat.width,flat.height)).resize((160,96)).convert("RGB")
 from endings import scene_frames
 strip('scene_'+n,list(scene_frames(base,k)))
# Pixel lettering on the original generated brass socket
glyph=Image.open('source/type.png').convert('RGBA').crop((163,574,199,618)).resize((14,14))
glyph=light(glyph,.72)
glyph.putalpha(255)
arrows=[]
for i in range(8):
 active=i>=4
 z=light(button,1.35 if active else .86)
 z.paste(light(glyph,1.55 if active else .85),(3,3))
 for y,row in enumerate(open('source/arrow.txt')):
  for x,c in enumerate(row.strip()):
   if c=='#':
    z.putpixel((x+4,y+5),(10,15,40,255))
    z.putpixel((x+4,y+4),(255,241,94,255) if active else (243,231,201,255))
 arrows.append(z.rotate(-90*i))
strip('steps',arrows)
