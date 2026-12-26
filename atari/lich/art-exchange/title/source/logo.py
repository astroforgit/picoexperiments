from PIL import Image,ImageDraw,ImageFilter
from pathlib import Path
p=Path(__file__).resolve().parents[1]
a=Image.new('L',(128,26));d=ImageDraw.Draw(a)
def shape(*pts):d.polygon(pts,255)
def line(w,*pts):d.line(pts,255,w,joint='curve')
# Each stem is cut separately. D, u, s, i, o, ł, e, k
shape(1,3,14,2,19,6,20,15,17,21,3,23,5,20,4,6)
d.polygon([9,6,13,6,16,9,16,15,13,18,10,18],0)
shape(22,9,28,8,27,17,30,18,33,16,32,8,38,7,37,18,39,21,34,22,33,20,29,22,24,21,23,18)
shape(53,8,51,12,48,10,45,11,45,12,52,15,53,19,49,22,40,21,40,17,46,19,48,18,40,14,39,11,43,8,49,7)
shape(54,9,60,8,59,19,61,21,55,22,56,13)
shape(55,4,58,2,60,4,58,6,55,6)
shape(62,11,66,8,73,8,76,11,76,18,72,22,65,21,62,18)
d.polygon([67,12,70,11,72,13,71,18,68,18,67,16],0)
shape(78,3,84,2,83,18,85,21,79,22,80,7)
shape(77,14,86,7,86,10,77,17)
shape(87,11,91,8,97,8,100,11,100,15,92,17,94,19,100,17,99,21,91,22,87,19)
d.polygon([91,14,92,11,95,11,96,13],0)
shape(101,4,107,2,106,13,111,8,117,8,110,15,115,20,111,22,106,17,106,22,102,22,103,7)
line(3,111,20,116,22,122,21,125,17,124,13,121,12,118,14,118,16,120,16)
out=Image.new('RGBA',a.size)
rim=a.filter(ImageFilter.MaxFilter(3))
out.paste('#140d16',(0,1,128,27),rim);out.paste('#180e14',(0,0,128,26),rim)
for y in range(26):
 for x in range(128):
  if not a.getpixel((x,y)):continue
  def has(dx,dy):return 0<=x+dx<128 and 0<=y+dy<26 and a.getpixel((x+dx,y+dy))
  moss=y<11 and (x+3*y//4)%19<8
  col=(['#ffe9a8','#ffc878','#da804b','#a2492d','#612629'],['#e8ff9b','#b0d45a','#729442','#48622e','#323d27'])[moss]
  v=0 if not has(0,-1) else 4 if not has(0,1) else 1 if not has(-1,0) else 3 if not has(1,0) or y>=18 else 1 if y<12 else 2
  out.putpixel((x,y),tuple(bytes.fromhex(col[v][1:]))+(255,))
out.save(p/'logo.png')
