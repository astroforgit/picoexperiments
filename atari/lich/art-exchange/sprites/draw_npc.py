from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parent
pal=list(Image.open(root.parent/'reference/palette16.png').convert('RGB').getdata())
# Each column is one NPC. The palette indices are hexadecimal.
rows="""
..555... ..dd6... .3b3b... .88.666. .9...9.. .b4.43.. ..5555..
.56fff.. .d6eddd. 3b6b33.. .e8f7776 .49694.. 343443b. ..51d1..
.6f1f1f. dddddd6d 3c6c6b3. ..476161 .255552. .44994.. .555555.
.56fff4f .2dfff2. 3616163. ..66ff66 .5a15a1. 4a14a14. .d69d66.
99166f.. .6f1f1f. 3c666c3. ..2.676. .d5555d. 454f544. .69d666.
9944544. .6ff4f6. b3dccd.. .82666.. .5dd5dd. .44f44.. .d67777d
.945454. .d22d2d. 33d3c3d. .282f62. .24942.. .4f4434. .6cdd6d.
.995.55. .2222dd. .33ddd3. .22d2d2. .55.55.. 44.44.4. .dc6d.c.
""".strip().splitlines()
im=Image.new('RGBA',(56,8))
for y,line in enumerate(rows):
 assert len(line.split())==7 and all(len(s)==8 for s in line.split())
 for x,c in enumerate(''.join(line.split())):
  if c!='.':im.putpixel((x,y),pal[int(c,16)]+(255,))
im.save(root/'npc.png')
im.resize((896,128),Image.Resampling.NEAREST).save(root/'npc-preview.png')
