"""Native 256x32 bottom panel: weapon, score and lives, boss dots.

Static art only; hud.asm and clock-hud.asm draw the changing parts:
  weapon icon (24x16 lanes)  byte 6,  rows 3-18   (patterns at HUD_PATTERNS)
  weapon number (8x8 digit)  byte 4,  rows 22-29
  upgrade dots (3)           bytes 6-7, rows 24-26
  score (8 digits)           byte 10, rows 12-19  (original routine $F48C)
  lives (8x8 digit)          byte 14, rows 21-28
  boss dots (2 x 16)         bytes 22-29, rows 12-14 and 19-21
"""
from PIL import Image,ImageDraw
from pathlib import Path
ROOT=Path(__file__).resolve().parent
HUD_PATTERNS=0x4F80 # four 48-byte weapon icons in retired enemy slots 0-1
FONT={'S':['111','100','111','001','111'],'C':['111','100','100','100','111'],'O':['111','101','101','101','111'],'R':['110','101','110','101','101'],'E':['111','100','110','100','111'],'T':['111','010','010','010','010'],'A':['010','101','111','101','101'],'G':['111','100','101','101','111'],'B':['110','101','110','101','110'],
      'W':['101','101','111','111','101'],'P':['110','101','110','100','100'],'N':['101','111','111','101','101'],'X':['101','101','010','101','101']}
# Twice-size lives icon: the twin-engine fighter seen in flight.
LIVES=["......#######.......",
       ".......###...##.....",
       "###.#######.###.....",
       "........###########.",
       "........#######.####",
       "###.##########.###..",
       "........###.........",
       ".......######......."]
def packed(im):
 return bytes(sum(int(im.getpixel((x+i,y)))<<(7-i) for i in range(8)) for y in range(im.height) for x in range(0,im.width,8))
def weapon_patterns():
 """24x16 shot lanes for weapons 1-4: one lane, two, a three-way spread, four."""
 out=[]
 for weapon in range(4):
  im=Image.new('1',(24,16));d=ImageDraw.Draw(im)
  if weapon==2:
   for slope in (-2,0,2):
    for k in range(3):
     x=1+k*8;y=7+slope*(k+1);d.line((x,y,x+4,y+slope//2),fill=1)
  else:
   for y in [(7,),(4,10),(1,7,13),(0,5,9,14)][weapon]:
    for k in range(3):d.line((1+k*8,y,5+k*8,y),fill=1)
  out.append(packed(im))
 return out
def build_hud(ram, write_patterns=True):
 from workshop import catalog
 im=Image.new('1',(256,32));d=ImageDraw.Draw(im);d.rectangle((0,0,255,31),outline=1)
 d.line((74,3,74,28),fill=1);d.line((166,3,166,28),fill=1)
 def label(x,y,text):
  for letter in text:
   for dy,row in enumerate(FONT[letter]):
    for dx,b in enumerate(row):
     if b=='1':d.point((x+dx,y+dy),fill=1)
   x+=4
 ship=next(s for s in catalog()['ships'] if s['id']=='ship-2')['frames'][0]
 for y in range(16):
  for x in range(40):
   if ship[y*40+x]:im.putpixel((4+x,3+y),1)
 label(4,24,'WEAPON');label(80,4,'SCORE');label(176,4,'BOSS');label(102,24,'X')
 for y,row in enumerate(LIVES):
  for x,c in enumerate(row):
   if c=='#':im.putpixel((80+x,21+y),1)
 ram[0x6684:0x6a84]=packed(im)
 patterns=weapon_patterns()
 if write_patterns:(ROOT/'hud-patterns.bin').write_bytes(b''.join(patterns))
 return im
