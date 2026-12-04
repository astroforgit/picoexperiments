"""Draw the native 256x192 one-bit title and the option row overlays."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[1]
canvas = Image.new("1", (256, 192))
pen = ImageDraw.Draw(canvas)
rng = Random(177)
for _ in range(108):
    x, y = rng.randrange(256), rng.randrange(192)
    if x > 150 or 89 < y < 109:
        pen.point((x,y), fill=1)
for x,y in ((244,21),(174,40),(198,145),(91,96),(232,155)):
    pen.line((x-2,y,x+2,y), fill=1)
    pen.line((x,y-3,x,y+3), fill=1)

# Pixel-engraved slab serif masthead with a fine offset edge and inline cuts.
font_dir = Path('/usr/share/fonts/truetype/dejavu')
serif = ImageFont.truetype(str(font_dir/'DejaVuSerif-Bold.ttf'), 70)
for word, y, width in [('MOTHER',6,166),('FUCKERS',46,184)]:
    mask = Image.new('L',(420,90))
    ImageDraw.Draw(mask).text((0,0),word,font=serif,fill=255,stroke_width=1)
    mask = mask.crop(mask.getbbox()).resize((width,37),Image.LANCZOS)
    mask = mask.point(lambda x: 255 if x>108 else 0).convert('1')
    canvas.paste(1,(9,y+2),mask)
    canvas.paste(0,(8,y+1),mask)
    canvas.paste(1,(6,y),mask)
    for yy in (30,32,34):
        for xx in range(width):
            if (xx+yy)%4==0 and mask.getpixel((xx,yy)):
                pen.point((6+xx,y+yy),fill=0)

# The interceptor is drawn in its own coordinates. Narrow foils, engine
# nacelles and the raised canopy each have independently shaded facets.
def project(point):
    u,v = point
    return round(179 + .81*u + .59*v), round(112 - .59*u + .81*v)
matrix=((0,8,2,10),(12,4,14,6),(3,11,1,9),(15,7,13,5))
def facet(points,shade,edge=True):
    polygon=list(map(project,points))
    mask=Image.new('1',canvas.size)
    ImageDraw.Draw(mask).polygon(polygon,fill=1)
    x0,y0,x1,y1=mask.getbbox()
    for y in range(y0,y1):
        for x in range(x0,x1):
            if mask.getpixel((x,y)):
                canvas.putpixel((x,y),int(matrix[y%4][x%4]<shade))
    if edge: pen.line(polygon+[polygon[0]], fill=1)
def line(points,ink=1):
    pen.line(list(map(project,points)),fill=ink)
for side in (-1,1):
    def wing(points,shade): facet([(u,v*side) for u,v in points],shade)
    wing([(-76,15),(-32,12),(-31,20)],7)
    wing([(-60,17),(-31,15),(-31,19)],16)
    wing([(-42,41),(-19,13),(31,5),(6,17)],7)
    wing([(-42,41),(6,17),(-15,24)],16)
    wing([(-41,39),(-33,23),(-17,14)],2)
    wing([(-36,11),(-27,8),(15,8),(32,13),(-20,20),(-36,18)],4)
    wing([(-32,12),(-22,10),(15,10),(26,13),(-24,15)],15)
    wing([(-35,12),(-30,13),(-30,17),(-35,18)],12)
    for u in (-19,-15,-11):
        line([(u,12*side),(u-2,15*side)],0)
facet([(-39,0),(-23,-9),(14,-9),(63,0),(17,8),(-25,8)],5)
facet([(-30,-2),(-11,-7),(24,-5),(63,0),(13,2),(-27,3)],16)
facet([(-11,-4),(-1,-8),(12,-7),(22,-3),(13,-1),(-8,0)],2)
line([(-8,-4),(1,-7),(10,-6)])
line([(23,3),(48,1)])
facet([(-31,1),(-44,-5),(-24,-6),(-10,0)],9)
pen.line((6,100,72,100),fill=1)
pen.line((6,174,249,174),fill=1)
small=ImageFont.truetype(str(font_dir/'DejaVuSansMono-Bold.ttf'),9)
pen.text((6,86),"RANDOM FIGHTER",fill=1,font=small)
pen.text((6,178),'FIRE  LAUNCH',fill=1,font=small)
pen.text((6,160-2),'C   CREDITS',fill=1,font=small)
pen.text((155,178),'GAME BY ASTROFOR',fill=1,font=small)
(root/'title.bin').write_bytes(canvas.tobytes())
menu=bytearray()
for row,text in [(104,'M   MUSIC  ON'),(104,'M   MUSIC  OFF'),
                 (118,'D   SUPER EASY  50'),(118,'D   VERY EASY   35'),
                 (118,'D   QUITE EASY  20'),(118,'D   EASY        10'),
                 (132,'L   LIVES'),(132,'L   ENERGY METER'),
                 (146,'B   BLINKING  ON'),(146,'B   BLINKING  OFF')]:
    strip=canvas.crop((0,row,256,row+8))
    ImageDraw.Draw(strip).text((6,-2),text,font=small,fill=1)
    menu.extend(strip.tobytes())
(root/'menu.bin').write_bytes(menu)

# Two engine plumes light up with the title cue. Only touch the dark pixels
# inside the plume facets, preserving the ship outline and menu lettering.
mask=Image.new('1',canvas.size)
for side in (-1,1):
    ImageDraw.Draw(mask).polygon([project((u,v*side)) for u,v in
                                  [(-74,15),(-34,12),(-33,20)]],fill=1)
with (root/'title-engines.asm').open('w') as f:
    for offset,(area,base) in enumerate(zip(mask.tobytes(),canvas.tobytes())):
        bits=area & ~base
        if bits and offset%32>=16:
            print(f' lda TITLE+{offset}\n eor #{bits}\n sta TITLE+{offset}',file=f)

# Alternate forty scanlines in the title display list while the popup is open.
popup=canvas.crop((0,76,256,116))
panel=ImageDraw.Draw(popup)
panel.rectangle((7,0,248,39),fill=0,outline=1)
for y,line in [(1,'CREDITS'),(10,'Game inspired by life.'),
               (19,'Some visual effects inspired by'),
               (28,'Speed Maza by Kuba Husak.')]:
    width=panel.textlength(line,font=small) if hasattr(panel,'textlength') else panel.textsize(line,font=small)[0]
    panel.text(((256-width)//2,y),line,font=small,fill=1)
panel.text((207,1),'C CLOSE',font=small,fill=1)
(root/'credits.bin').write_bytes(popup.tobytes())
