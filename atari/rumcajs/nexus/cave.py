"""Turn the cave painting into the cartridge's masonry faces and ledge caps."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
# Existing solid tile slots for the full 32x24 painted wall repeat.
WALL = ((150,151,152,153),
        (182,183,168,169),
        (110,111,126,127))
FILL = (69,184,185,186,166,167,109,107,125)
CAP = (123,108,124)

# IDs 1..36 are vacant in the terrain bank. Icons use a separate bank.
RELIEF_IDS = range(1,37)
# More unadorned rock than ornaments, so the occasional carving stands out.
MOTIFS = (0,1,0,2,1,0,3,1,4,0,5,1,6,0,7,8)

def wall_tile(x,y):
    # Pick a 16px panel in world coordinates, then its 8px quadrant. Offset
    # alternate courses so neither the panel seams nor block boundaries line up.
    course=y//2
    column=(x+(course&1))//2
    seed=(column*73856093 ^ course*19349663) & 0xffffffff
    seed=((seed^(seed>>16))*0x45d9f3b) & 0xffffffff
    motif=MOTIFS[(seed^(seed>>16))&15]
    return 1+4*motif+2*(y&1)+((x+course)&1)

def cave_tiles():
    source = Image.open(ROOT/'sprites/cave-masonry.png').convert('RGB')
    # Four staggered courses in 24 pixels leave each stone readable on an 8px grid.
    palette = bytes.fromhex('292229 393540 414b61 505970 646d80 80838c 999591 b9ada0 d5bd9b e8d3ad 5f593e 888046 554133 765139 aa7645 d69d4c')
    swatch = Image.new('P',(1,1))
    swatch.putpalette(palette + palette[:3]*240)
    painting = source.resize((32,24),Image.Resampling.LANCZOS).quantize(
        palette=swatch,dither=Image.Dither.NONE)
    tiles = {}
    def crop(i,x,y):
        tiles[i]=painting.crop((x,y,x+8,y+8))
    for row,ids in enumerate(WALL):
        for col,i in enumerate(ids):
            crop(i,col*8,row*8)
    for j,i in enumerate(FILL):
        crop(i,8*(j%4),8*(j//4))
    light=max(range(16),key=lambda n:sum(painting.getpalette()[3*n:3*n+3]))
    for j,i in enumerate(CAP):
        crop(i,8*j,0)
        for x in range(8):
            tiles[i].putpixel((x,0 if (x+j)%7 else 1),light)
    relief=Image.open(ROOT/'sprites/cave-reliefs.png').convert('RGB')
    for motif in range(9):
        x,y=motif%3,motif//3
        patch=relief.crop((x*relief.width//3,y*relief.height//3,
                           (x+1)*relief.width//3,(y+1)*relief.height//3))
        # Lift midtones before palette reduction so the chisel marks survive
        # on an actual 16px panel, while keeping mortar dark.
        patch=patch.resize((16,16),Image.Resampling.LANCZOS)
        patch=patch.point(lambda n:max(0,min(255,round((n-25)*1.32+24)))).quantize(
            palette=swatch,dither=Image.Dither.NONE)
        for q in range(4):
            u,v=(q%2)*8,(q//2)*8
            tiles[1+4*motif+q]=patch.crop((u,v,u+8,v+8))
    return tiles,bytes(painting.getpalette()[:48])
