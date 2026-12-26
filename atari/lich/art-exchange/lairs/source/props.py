from extras import decor,props
from PIL import Image,ImageDraw
import banks as b, sys
def draw(i):
 b.setup(i)
 def new(w,h):
  global img,d
  img=Image.new('RGBA',(w,h))
  d=ImageDraw.Draw(img)
 def color(c):return tuple(b.pal[int(c,16)])+(255,)
 def line(c,*p):d.line(p,color(c))
 def rect(c,*p):d.rectangle(p,color(c))
 def stamp(x,y,rows):
  for j,row in enumerate(rows.split()):
   for k,c in enumerate(row):
    if c!='.':img.putpixel((x+k,y+j),color(c))
 def save(name):img.save(b.root/(name+'.png'))
 new(16,12)
 if i==2:
  stamp(0,0,'...76 ...86 ..cddc .dfeedc eeeeeddc .ccdc66 ..76dde. .76efeed .76ccdc6 .66..76 ...e.6. .d')
  stamp(8,0,'...67 ...87 ..deed. .efeedd. efeddcdc ccc6c6c6 .d.7.7. ..67.76 .d.6.c. ...e..d .f...c. ...d')
 else:decor(i,stamp)
 save('decor')
 new(32,16)
 if i==2:
  for x,y in [(1,3),(10,0),(16,5),(26,2)]:
   line('6',x+2,y+3,x+1,14);line('9',x+3,y+3,x+2,14);line('7',x+4,y+3,x+3,14)
   stamp(x,y,'..dd. .efee. eefedd eddddc c6c6c6')
  for x,y in [(0,9),(11,11),(18,8),(24,10)]:stamp(x,y,'.dee. efdcc c6c66 .76. 6766')
  for x in range(0,32,8):stamp(x,13,'..9787. .78a976 66767666')
 else:props(i,stamp,line,rect)
 save('props')
 screen=Image.new('RGB',(64,20),tuple(b.pal[2]))
 tile=Image.open(b.root/'tiles.png')
 for x in (0,8,16,24):
  screen.paste(tile.crop((48,0,56,8)),(x,4));screen.paste(tile.crop((8,16,16,24)),(x,12))
 for name,x in [('decor',8),('props',32)]:
  o=Image.open(b.root/(name+'.png'));screen.paste(o,(x,4),o)
 screen.resize((512,160),Image.Resampling.NEAREST).save(b.root/'source/props-check.png')
if __name__=='__main__':
 for n in sys.argv[1:]:draw(int(n))
